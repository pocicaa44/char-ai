import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../constants/app_constants.dart';

part 'app_database.g.dart';

/// Custom AI character personas stored locally in SQLite.
class Characters extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get avatarPath => text().nullable()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get personality => text().withDefault(const Constant(''))();
  TextColumn get scenario => text().withDefault(const Constant(''))();
  TextColumn get speakingStyle => text().withDefault(const Constant(''))();
  TextColumn get firstMessage => text().withDefault(const Constant(''))();
  TextColumn get exampleDialogue => text().withDefault(const Constant(''))();
  TextColumn get language => text().withDefault(
    const Constant(AppConstants.defaultCharacterLanguage),
  )();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Single persistent chat session per character.
class Chats extends Table {
  TextColumn get id => text()();
  TextColumn get characterId => text().unique().references(
    Characters,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get title => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Ordered conversation messages belonging to a chat session.
@TableIndex(name: 'idx_messages_chat_sequence', columns: {#chatId, #sequence})
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => text()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get sequence => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Singleton local user persona profile (`id = 1`).
class UserProfiles extends Table {
  IntColumn get id => integer()();
  TextColumn get name =>
      text().withDefault(const Constant(AppConstants.defaultUserName))();
  TextColumn get personaContext => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Singleton non-secret application settings (`id = 1`).
///
/// The API key is never stored here; it lives exclusively in
/// `FlutterSecureStorage`.
class AppSettings extends Table {
  IntColumn get id => integer()();
  TextColumn get baseUrl =>
      text().withDefault(const Constant(AppConstants.defaultBaseUrl))();
  TextColumn get modelId =>
      text().withDefault(const Constant(AppConstants.defaultModelId))();
  TextColumn get appLanguage =>
      text().withDefault(const Constant(AppConstants.defaultAppLanguage))();
  TextColumn get tokenCompression => text().withDefault(
    const Constant(AppConstants.defaultTokenCompression),
  )();
  TextColumn get themeMode =>
      text().withDefault(const Constant(AppConstants.defaultThemeMode))();
  BoolColumn get longTermMemoryEnabled => boolean().withDefault(
    const Constant(AppConstants.defaultLongTermMemoryEnabled),
  )();
  TextColumn get memoryModelId =>
      text().withDefault(const Constant(AppConstants.defaultMemoryModelId))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Per-chat Hybrid Long-Term Memory metadata and compressed Core Memory
/// paragraph (capped at ~150 tokens).
class ChatMemoryStates extends Table {
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get coreMemory => text().withDefault(const Constant(''))();
  IntColumn get lastProcessedSequence =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {chatId};
}

/// Medium-term rolling summaries covering chunks of ~10–15 messages.
///
/// Once 3–5 rolling summaries accumulate for a chat, they are hierarchically
/// compressed into [ChatMemoryStates.coreMemory] and deleted.
@TableIndex(
  name: 'idx_memory_summaries_chat_seq',
  columns: {#chatId, #endSequence},
)
class MemorySummaries extends Table {
  TextColumn get id => text()();
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get summary => text()();
  IntColumn get startSequence => integer()();
  IntColumn get endSequence => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Long-term Fact Book storing concise, permanent facts about the user or the
/// user-character relationship for selective retrieval per turn.
@TableIndex(
  name: 'idx_memory_facts_chat_updated',
  columns: {#chatId, #updatedAt},
)
class MemoryFacts extends Table {
  TextColumn get id => text()();
  TextColumn get chatId =>
      text().references(Chats, #id, onDelete: KeyAction.cascade)();
  TextColumn get content => text()();
  TextColumn get normalizedContent => text()();
  TextColumn get searchTokens => text().withDefault(const Constant(''))();
  IntColumn get sourceSequence => integer().withDefault(const Constant(0))();
  IntColumn get hitCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local SQLite database powered by Drift for `char_ai`.
@DriftDatabase(
  tables: [
    Characters,
    Chats,
    Messages,
    UserProfiles,
    AppSettings,
    ChatMemoryStates,
    MemorySummaries,
    MemoryFacts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Primary key value used for singleton tables (`UserProfiles`, `AppSettings`).
  static const int singletonRowId = 1;

  bool _fts5Available = false;

  /// True when the active SQLite runtime supports the `memory_facts_fts` FTS5
  /// virtual table index.
  bool get isFts5Available => _fts5Available;

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.addColumn(characters, characters.language);
        await m.addColumn(appSettings, appSettings.appLanguage);
      }
      if (from < 3) {
        await m.addColumn(appSettings, appSettings.tokenCompression);
      }
      if (from < 4) {
        await m.addColumn(appSettings, appSettings.themeMode);
      }
      if (from < 5) {
        await m.addColumn(appSettings, appSettings.longTermMemoryEnabled);
        await m.addColumn(appSettings, appSettings.memoryModelId);
        await m.createTable(chatMemoryStates);
        await m.createTable(memorySummaries);
        await m.createTable(memoryFacts);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA synchronous = NORMAL');
      await customStatement('PRAGMA temp_store = MEMORY');
      await _ensureFts5Index();
    },
  );

  Future<void> _ensureFts5Index() async {
    try {
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS memory_facts_fts USING fts5('
        'fact_id UNINDEXED, '
        'chat_id UNINDEXED, '
        'content, '
        'search_tokens, '
        "tokenize = 'unicode61 remove_diacritics 2'"
        ')',
      );
      _fts5Available = true;
    } catch (_) {
      // Gracefully degrade to pure-Dart keyword & trigram scoring when a host
      // SQLite build omits FTS5.
      _fts5Available = false;
    }
  }

  /// Inserts or replaces a single fact entry inside `memory_facts_fts` when
  /// FTS5 is available.
  Future<void> upsertMemoryFtsFact({
    required String factId,
    required String chatId,
    required String content,
    required String searchTokens,
  }) async {
    if (!_fts5Available) {
      return;
    }
    await customStatement(
      'DELETE FROM memory_facts_fts WHERE fact_id = ?',
      <Object?>[factId],
    );
    await customStatement(
      'INSERT INTO memory_facts_fts(fact_id, chat_id, content, search_tokens) '
      'VALUES (?, ?, ?, ?)',
      <Object?>[factId, chatId, content, searchTokens],
    );
  }

  /// Removes a single fact entry from `memory_facts_fts` when FTS5 is enabled.
  Future<void> deleteMemoryFtsFact(String factId) async {
    if (!_fts5Available) {
      return;
    }
    await customStatement(
      'DELETE FROM memory_facts_fts WHERE fact_id = ?',
      <Object?>[factId],
    );
  }

  /// Removes all FTS5 entries belonging to [chatId] (e.g. on chat reset or
  /// character cascade deletion).
  Future<void> deleteMemoryFtsForChat(String chatId) async {
    if (!_fts5Available) {
      return;
    }
    await customStatement(
      'DELETE FROM memory_facts_fts WHERE chat_id = ?',
      <Object?>[chatId],
    );
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'char_ai_db');
  }
}
