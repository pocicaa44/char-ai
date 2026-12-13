import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../domain/memory_models.dart';
import '../domain/memory_retriever.dart';

/// Persistent local repository for Hybrid Long-Term Memory backed by Drift
/// SQLite (`ChatMemoryStates`, `MemorySummaries`, `MemoryFacts`) and SQLite
/// FTS5 (`memory_facts_fts`) with transparent pure-Dart fallback.
class MemoryRepository {
  MemoryRepository(this._db, {MemoryRetriever? retriever, Uuid? uuid})
    : _retriever = retriever ?? const MemoryRetriever(),
      _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final MemoryRetriever _retriever;
  final Uuid _uuid;

  /// Whether the underlying SQLite runtime currently exposes FTS5 search.
  bool get isFts5Available => _db.isFts5Available;

  /// Loads per-chat memory metadata and compressed Core Memory.
  Future<ChatMemoryStateModel> getMemoryState(String chatId) async {
    final row = await (_db.select(
      _db.chatMemoryStates,
    )..where((t) => t.chatId.equals(chatId))).getSingleOrNull();
    return row == null ? ChatMemoryStateModel.empty(chatId) : _mapStateRow(row);
  }

  /// Watches per-chat memory metadata reactively.
  Stream<ChatMemoryStateModel> watchMemoryState(String chatId) {
    return (_db.select(
      _db.chatMemoryStates,
    )..where((t) => t.chatId.equals(chatId))).watchSingleOrNull().map(
      (row) =>
          row == null ? ChatMemoryStateModel.empty(chatId) : _mapStateRow(row),
    );
  }

  /// Loads unmerged rolling summaries for [chatId] ordered chronologically.
  Future<List<MemorySummaryModel>> getSummaries(String chatId) async {
    final rows =
        await (_db.select(_db.memorySummaries)
              ..where((t) => t.chatId.equals(chatId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.endSequence),
                (t) => OrderingTerm.asc(t.createdAt),
              ]))
            .get();
    return rows.map(_mapSummaryRow).toList(growable: false);
  }

  /// Watches unmerged rolling summaries for [chatId] ordered chronologically.
  Stream<List<MemorySummaryModel>> watchSummaries(String chatId) {
    return (_db.select(_db.memorySummaries)
          ..where((t) => t.chatId.equals(chatId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.endSequence),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch()
        .map((rows) => rows.map(_mapSummaryRow).toList(growable: false));
  }

  /// Loads all stored Fact Book entries for [chatId], newest first.
  Future<List<MemoryFactModel>> getFacts(String chatId) async {
    final rows =
        await (_db.select(_db.memoryFacts)
              ..where((t) => t.chatId.equals(chatId))
              ..orderBy([
                (t) => OrderingTerm.desc(t.updatedAt),
                (t) => OrderingTerm.desc(t.createdAt),
              ]))
            .get();
    return rows.map(_mapFactRow).toList(growable: false);
  }

  /// Watches all stored Fact Book entries for [chatId], newest first.
  Stream<List<MemoryFactModel>> watchFacts(String chatId) {
    return (_db.select(_db.memoryFacts)
          ..where((t) => t.chatId.equals(chatId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch()
        .map((rows) => rows.map(_mapFactRow).toList(growable: false));
  }

  /// Watches the combined [ChatMemorySnapshot] (state + summaries + facts) for
  /// [chatId].
  Stream<ChatMemorySnapshot> watchSnapshot(String chatId) {
    late final StreamController<ChatMemorySnapshot> controller;
    StreamSubscription<ChatMemoryStateModel>? stateSub;
    StreamSubscription<List<MemorySummaryModel>>? summarySub;
    StreamSubscription<List<MemoryFactModel>>? factSub;

    ChatMemoryStateModel? latestState;
    List<MemorySummaryModel>? latestSummaries;
    List<MemoryFactModel>? latestFacts;

    void emitIfReady() {
      if (controller.isClosed ||
          latestState == null ||
          latestSummaries == null ||
          latestFacts == null) {
        return;
      }
      controller.add(
        ChatMemorySnapshot(
          state: latestState!,
          summaries: latestSummaries!,
          facts: latestFacts!,
        ),
      );
    }

    controller = StreamController<ChatMemorySnapshot>(
      onListen: () {
        stateSub = watchMemoryState(chatId).listen((value) {
          latestState = value;
          emitIfReady();
        }, onError: controller.addError);
        summarySub = watchSummaries(chatId).listen((value) {
          latestSummaries = value;
          emitIfReady();
        }, onError: controller.addError);
        factSub = watchFacts(chatId).listen((value) {
          latestFacts = value;
          emitIfReady();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await Future.wait(<Future<void>>[
          if (stateSub != null) stateSub!.cancel(),
          if (summarySub != null) summarySub!.cancel(),
          if (factSub != null) factSub!.cancel(),
        ]);
      },
    );

    return controller.stream;
  }

  /// Read-only selective retrieval for a single chat request.
  ///
  /// Loads compressed `coreMemory`, active unmerged `rollingSummary`, and only
  /// the top [maxFacts] (2–3) Fact Book entries relevant to [queryText] via
  /// SQLite FTS5 + bilingual EN/ID relevance ranking.
  Future<InjectedMemoryContext> retrieveRelevantContext({
    required String chatId,
    required String queryText,
    int maxFacts = AppConstants.memoryMaxInjectedFacts,
  }) async {
    final results = await Future.wait<Object?>(<Future<Object?>>[
      getMemoryState(chatId),
      getSummaries(chatId),
      _searchRelevantFacts(
        chatId: chatId,
        queryText: queryText,
        maxFacts: maxFacts,
      ),
    ]);

    final memState = results[0] as ChatMemoryStateModel;
    final summaries = results[1] as List<MemorySummaryModel>;
    final matchedFacts = results[2] as List<MemoryFactModel>;

    final joinedRolling = summaries
        .map((s) => s.summary.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');

    return InjectedMemoryContext(
      coreMemory: memState.coreMemory.trim(),
      rollingSummary: joinedRolling,
      relevantFacts: matchedFacts
          .map((f) => f.content.trim())
          .where((s) => s.isNotEmpty)
          .toList(growable: false),
      lastProcessedSequence: memState.lastProcessedSequence,
    );
  }

  /// Transactionally persists newly extracted facts (with near-duplicate
  /// filtering), an optional rolling summary, and advances
  /// `lastProcessedSequence` monotonically.
  ///
  /// Returns the number of genuinely new facts inserted.
  Future<int> saveExtractionBatch({
    required String chatId,
    required List<String> newFacts,
    required String rollingSummary,
    required int startSequence,
    required int endSequence,
  }) {
    return _db.transaction(() async {
      final now = DateTime.now();
      var insertedCount = 0;

      if (newFacts.isNotEmpty) {
        final existingRows = await (_db.select(
          _db.memoryFacts,
        )..where((t) => t.chatId.equals(chatId))).get();
        final existingTexts = existingRows
            .map((r) => r.content)
            .toList(growable: true);

        for (final rawFact in newFacts) {
          final content = rawFact.trim();
          if (content.isEmpty) {
            continue;
          }
          if (_retriever.isNearDuplicate(content, existingTexts)) {
            continue;
          }

          final factId = _uuid.v4();
          final normalized = _retriever.normalizeForDedup(content);
          final searchTokens = _retriever.buildSearchTokens(content);

          await _db
              .into(_db.memoryFacts)
              .insert(
                MemoryFactsCompanion.insert(
                  id: factId,
                  chatId: chatId,
                  content: content,
                  normalizedContent: normalized,
                  searchTokens: Value(searchTokens),
                  sourceSequence: Value(endSequence),
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          await _db.upsertMemoryFtsFact(
            factId: factId,
            chatId: chatId,
            content: content,
            searchTokens: searchTokens,
          );
          existingTexts.add(content);
          insertedCount++;
        }
      }

      final trimmedSummary = rollingSummary.trim();
      if (trimmedSummary.isNotEmpty) {
        await _db
            .into(_db.memorySummaries)
            .insert(
              MemorySummariesCompanion.insert(
                id: _uuid.v4(),
                chatId: chatId,
                summary: trimmedSummary,
                startSequence: startSequence,
                endSequence: endSequence,
                createdAt: now,
              ),
            );
      }

      final existingState = await (_db.select(
        _db.chatMemoryStates,
      )..where((t) => t.chatId.equals(chatId))).getSingleOrNull();
      final nextSeq =
          existingState != null &&
              existingState.lastProcessedSequence > endSequence
          ? existingState.lastProcessedSequence
          : endSequence;

      await _db
          .into(_db.chatMemoryStates)
          .insertOnConflictUpdate(
            ChatMemoryStatesCompanion(
              chatId: Value(chatId),
              coreMemory: Value(existingState?.coreMemory ?? ''),
              lastProcessedSequence: Value(nextSeq),
              updatedAt: Value(now),
            ),
          );

      return insertedCount;
    });
  }

  /// Transactionally saves the hierarchically compressed [compressedCoreMemory]
  /// paragraph and deletes all [mergedSummaryIds] that were folded into it.
  Future<void> applyHierarchicalCompression({
    required String chatId,
    required String compressedCoreMemory,
    required List<String> mergedSummaryIds,
  }) {
    return _db.transaction(() async {
      final now = DateTime.now();
      final existingState = await (_db.select(
        _db.chatMemoryStates,
      )..where((t) => t.chatId.equals(chatId))).getSingleOrNull();

      await _db
          .into(_db.chatMemoryStates)
          .insertOnConflictUpdate(
            ChatMemoryStatesCompanion(
              chatId: Value(chatId),
              coreMemory: Value(compressedCoreMemory.trim()),
              lastProcessedSequence: Value(
                existingState?.lastProcessedSequence ?? 0,
              ),
              updatedAt: Value(now),
            ),
          );

      if (mergedSummaryIds.isNotEmpty) {
        await (_db.delete(_db.memorySummaries)..where(
              (t) => t.chatId.equals(chatId) & t.id.isIn(mergedSummaryIds),
            ))
            .go();
      }
    });
  }

  /// Manually inserts a user-authored fact into [chatId]'s Fact Book, skipping
  /// exact or near-duplicates. Returns the created model or `null` if duplicate
  /// or blank.
  Future<MemoryFactModel?> addManualFact({
    required String chatId,
    required String content,
  }) {
    return _db.transaction(() async {
      final trimmed = content.trim();
      if (trimmed.isEmpty) {
        return null;
      }

      final existingRows = await (_db.select(
        _db.memoryFacts,
      )..where((t) => t.chatId.equals(chatId))).get();
      if (_retriever.isNearDuplicate(
        trimmed,
        existingRows.map((r) => r.content),
      )) {
        return null;
      }

      final now = DateTime.now();
      final id = _uuid.v4();
      final normalized = _retriever.normalizeForDedup(trimmed);
      final searchTokens = _retriever.buildSearchTokens(trimmed);

      await _db
          .into(_db.memoryFacts)
          .insert(
            MemoryFactsCompanion.insert(
              id: id,
              chatId: chatId,
              content: trimmed,
              normalizedContent: normalized,
              searchTokens: Value(searchTokens),
              sourceSequence: const Value(0),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.upsertMemoryFtsFact(
        factId: id,
        chatId: chatId,
        content: trimmed,
        searchTokens: searchTokens,
      );

      return MemoryFactModel(
        id: id,
        chatId: chatId,
        content: trimmed,
        normalizedContent: normalized,
        searchTokens: searchTokens,
        sourceSequence: 0,
        hitCount: 0,
        createdAt: now,
        updatedAt: now,
      );
    });
  }

  /// Deletes a single fact by [factId] from both `MemoryFacts` and FTS5.
  Future<void> deleteFact(String factId) {
    return _db.transaction(() async {
      await (_db.delete(
        _db.memoryFacts,
      )..where((t) => t.id.equals(factId))).go();
      await _db.deleteMemoryFtsFact(factId);
    });
  }

  /// Rolls back any stored memory records derived from messages at or after
  /// [fromSequence] (rolling summaries whose `endSequence >= fromSequence`,
  /// extracted facts whose `sourceSequence >= fromSequence` plus their FTS5
  /// rows, and Core Memory if [fromSequence] falls within the compressed core
  /// window). Manual facts (`sourceSequence == 0`) are preserved.
  Future<MemoryRollbackResult> rollbackFromSequence({
    required String chatId,
    required int fromSequence,
  }) {
    if (fromSequence <= 0) {
      return Future<MemoryRollbackResult>.value(MemoryRollbackResult.none);
    }

    return _db.transaction(() async {
      final stateRow = await (_db.select(
        _db.chatMemoryStates,
      )..where((t) => t.chatId.equals(chatId))).getSingleOrNull();
      final existingSummaries = await getSummaries(chatId);

      final prevProcessed = stateRow?.lastProcessedSequence ?? 0;
      final existingCore = stateRow?.coreMemory.trim() ?? '';
      final coreCoveredThrough = existingCore.isEmpty
          ? 0
          : (existingSummaries.isNotEmpty
                ? existingSummaries
                          .map((s) => s.startSequence)
                          .reduce((a, b) => a < b ? a : b) -
                      1
                : prevProcessed);
      final coreInvalidated =
          existingCore.isNotEmpty && fromSequence <= coreCoveredThrough;

      final affectedSummaries = existingSummaries
          .where((s) => s.endSequence >= fromSequence)
          .toList(growable: false);

      final affectedFacts =
          await (_db.select(_db.memoryFacts)..where(
                (t) =>
                    t.chatId.equals(chatId) &
                    t.sourceSequence.isBiggerOrEqualValue(fromSequence),
              ))
              .get();

      final int nextProcessed;
      if (coreInvalidated) {
        nextProcessed = 0;
      } else if (prevProcessed < fromSequence) {
        nextProcessed = prevProcessed;
      } else {
        var candidate = fromSequence - 1;
        for (final summary in affectedSummaries) {
          if (summary.startSequence - 1 < candidate) {
            candidate = summary.startSequence - 1;
          }
        }
        nextProcessed = candidate < 0 ? 0 : candidate;
      }

      if (!coreInvalidated &&
          affectedSummaries.isEmpty &&
          affectedFacts.isEmpty &&
          nextProcessed == prevProcessed) {
        return MemoryRollbackResult(
          previousProcessedSequence: prevProcessed,
          newProcessedSequence: nextProcessed,
        );
      }

      if (affectedFacts.isNotEmpty) {
        final factIds = affectedFacts.map((f) => f.id).toList(growable: false);
        await (_db.delete(
          _db.memoryFacts,
        )..where((t) => t.chatId.equals(chatId) & t.id.isIn(factIds))).go();
        for (final factId in factIds) {
          await _db.deleteMemoryFtsFact(factId);
        }
      }

      if (affectedSummaries.isNotEmpty) {
        final summaryIds = affectedSummaries
            .map((s) => s.id)
            .toList(growable: false);
        await (_db.delete(
          _db.memorySummaries,
        )..where((t) => t.chatId.equals(chatId) & t.id.isIn(summaryIds))).go();
      }

      if (stateRow != null) {
        await (_db.update(
          _db.chatMemoryStates,
        )..where((t) => t.chatId.equals(chatId))).write(
          ChatMemoryStatesCompanion(
            coreMemory: Value(coreInvalidated ? '' : stateRow.coreMemory),
            lastProcessedSequence: Value(nextProcessed),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      return MemoryRollbackResult(
        factsRemoved: affectedFacts.length,
        summariesRemoved: affectedSummaries.length,
        coreMemoryCleared: coreInvalidated,
        previousProcessedSequence: prevProcessed,
        newProcessedSequence: nextProcessed,
      );
    });
  }

  /// Clears all Long-Term Memory data (facts, FTS5 index, rolling summaries,
  /// and core memory state) for [chatId].
  Future<void> clearMemoryForChat(String chatId) {
    return _db.transaction(() async {
      await (_db.delete(
        _db.memoryFacts,
      )..where((t) => t.chatId.equals(chatId))).go();
      await (_db.delete(
        _db.memorySummaries,
      )..where((t) => t.chatId.equals(chatId))).go();
      await (_db.delete(
        _db.chatMemoryStates,
      )..where((t) => t.chatId.equals(chatId))).go();
      await _db.deleteMemoryFtsForChat(chatId);
    });
  }

  Future<List<MemoryFactModel>> _searchRelevantFacts({
    required String chatId,
    required String queryText,
    required int maxFacts,
  }) async {
    if (maxFacts <= 0 || queryText.trim().isEmpty) {
      return const <MemoryFactModel>[];
    }

    final ftsMatchedIds = <String>{};
    List<MemoryFactModel> candidates = const <MemoryFactModel>[];

    if (_db.isFts5Available) {
      final ftsQuery = _retriever.buildFtsQuery(queryText);
      if (ftsQuery.isNotEmpty) {
        try {
          final ftsRows = await _db
              .customSelect(
                'SELECT fact_id FROM memory_facts_fts '
                'WHERE chat_id = ? AND memory_facts_fts MATCH ? '
                'ORDER BY bm25(memory_facts_fts) '
                'LIMIT 24',
                variables: <Variable<Object>>[
                  Variable.withString(chatId),
                  Variable.withString(ftsQuery),
                ],
              )
              .get();

          for (final row in ftsRows) {
            final id = row.read<String>('fact_id');
            if (id.isNotEmpty) {
              ftsMatchedIds.add(id);
            }
          }

          if (ftsMatchedIds.isNotEmpty) {
            final rows =
                await (_db.select(_db.memoryFacts)..where(
                      (t) => t.chatId.equals(chatId) & t.id.isIn(ftsMatchedIds),
                    ))
                    .get();
            candidates = rows.map(_mapFactRow).toList(growable: false);
          }
        } catch (_) {
          // Safely fall back to direct table scan + Dart ranking if FTS5 query
          // fails on unexpected input.
          candidates = const <MemoryFactModel>[];
        }
      }
    }

    // Fall back to recent facts when FTS5 is unavailable or had no token hits
    // (allowing fuzzy character trigram recall for typos / dialect variants).
    if (candidates.isEmpty) {
      final recentRows =
          await (_db.select(_db.memoryFacts)
                ..where((t) => t.chatId.equals(chatId))
                ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
                ..limit(150))
              .get();
      candidates = recentRows.map(_mapFactRow).toList(growable: false);
    }

    return _retriever.rankFacts(
      queryText: queryText,
      candidates: candidates,
      maxResults: maxFacts,
      ftsMatchedIds: ftsMatchedIds,
    );
  }

  ChatMemoryStateModel _mapStateRow(ChatMemoryState row) {
    return ChatMemoryStateModel(
      chatId: row.chatId,
      coreMemory: row.coreMemory,
      lastProcessedSequence: row.lastProcessedSequence,
      updatedAt: row.updatedAt,
    );
  }

  MemorySummaryModel _mapSummaryRow(MemorySummary row) {
    return MemorySummaryModel(
      id: row.id,
      chatId: row.chatId,
      summary: row.summary,
      startSequence: row.startSequence,
      endSequence: row.endSequence,
      createdAt: row.createdAt,
    );
  }

  MemoryFactModel _mapFactRow(MemoryFact row) {
    return MemoryFactModel(
      id: row.id,
      chatId: row.chatId,
      content: row.content,
      normalizedContent: row.normalizedContent,
      searchTokens: row.searchTokens,
      sourceSequence: row.sourceSequence,
      hitCount: row.hitCount,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
