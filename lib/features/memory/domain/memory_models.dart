import 'package:flutter/foundation.dart';

/// Immutable long-term fact stored in a character's Fact Book (`MemoryFacts`).
class MemoryFactModel {
  const MemoryFactModel({
    required this.id,
    required this.chatId,
    required this.content,
    required this.normalizedContent,
    this.searchTokens = '',
    this.sourceSequence = 0,
    this.hitCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String chatId;
  final String content;
  final String normalizedContent;
  final String searchTokens;
  final int sourceSequence;
  final int hitCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  MemoryFactModel copyWith({
    String? id,
    String? chatId,
    String? content,
    String? normalizedContent,
    String? searchTokens,
    int? sourceSequence,
    int? hitCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MemoryFactModel(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      content: content ?? this.content,
      normalizedContent: normalizedContent ?? this.normalizedContent,
      searchTokens: searchTokens ?? this.searchTokens,
      sourceSequence: sourceSequence ?? this.sourceSequence,
      hitCount: hitCount ?? this.hitCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MemoryFactModel &&
        other.id == id &&
        other.chatId == chatId &&
        other.content == content &&
        other.normalizedContent == normalizedContent &&
        other.searchTokens == searchTokens &&
        other.sourceSequence == sourceSequence &&
        other.hitCount == hitCount &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    chatId,
    content,
    normalizedContent,
    searchTokens,
    sourceSequence,
    hitCount,
    createdAt,
    updatedAt,
  );
}

/// Medium-term rolling summary covering a batch of ~10–15 messages.
class MemorySummaryModel {
  const MemorySummaryModel({
    required this.id,
    required this.chatId,
    required this.summary,
    required this.startSequence,
    required this.endSequence,
    required this.createdAt,
  });

  final String id;
  final String chatId;
  final String summary;
  final int startSequence;
  final int endSequence;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MemorySummaryModel &&
        other.id == id &&
        other.chatId == chatId &&
        other.summary == summary &&
        other.startSequence == startSequence &&
        other.endSequence == endSequence &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, chatId, summary, startSequence, endSequence, createdAt);
}

/// Per-chat memory state tracking compressed Core Memory and the highest
/// processed message sequence number.
class ChatMemoryStateModel {
  const ChatMemoryStateModel({
    required this.chatId,
    this.coreMemory = '',
    this.lastProcessedSequence = 0,
    required this.updatedAt,
  });

  factory ChatMemoryStateModel.empty(String chatId) {
    return ChatMemoryStateModel(
      chatId: chatId,
      coreMemory: '',
      lastProcessedSequence: 0,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  final String chatId;
  final String coreMemory;
  final int lastProcessedSequence;
  final DateTime updatedAt;

  bool get hasCoreMemory => coreMemory.trim().isNotEmpty;

  ChatMemoryStateModel copyWith({
    String? chatId,
    String? coreMemory,
    int? lastProcessedSequence,
    DateTime? updatedAt,
  }) {
    return ChatMemoryStateModel(
      chatId: chatId ?? this.chatId,
      coreMemory: coreMemory ?? this.coreMemory,
      lastProcessedSequence:
          lastProcessedSequence ?? this.lastProcessedSequence,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMemoryStateModel &&
        other.chatId == chatId &&
        other.coreMemory == coreMemory &&
        other.lastProcessedSequence == lastProcessedSequence &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode =>
      Object.hash(chatId, coreMemory, lastProcessedSequence, updatedAt);
}

/// Complete reactive snapshot of a chat's Hybrid Memory for inspection & management.
class ChatMemorySnapshot {
  const ChatMemorySnapshot({
    required this.state,
    this.summaries = const <MemorySummaryModel>[],
    this.facts = const <MemoryFactModel>[],
  });

  final ChatMemoryStateModel state;
  final List<MemorySummaryModel> summaries;
  final List<MemoryFactModel> facts;

  bool get isEmpty =>
      !state.hasCoreMemory && summaries.isEmpty && facts.isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMemorySnapshot &&
        other.state == state &&
        listEquals(other.summaries, summaries) &&
        listEquals(other.facts, facts);
  }

  @override
  int get hashCode =>
      Object.hash(state, Object.hashAll(summaries), Object.hashAll(facts));
}

/// Lightweight selectively-retrieved memory bundle injected into a single chat
/// request's system prompt using zero-fluff bracket tags.
class InjectedMemoryContext {
  const InjectedMemoryContext({
    this.coreMemory = '',
    this.rollingSummary = '',
    this.relevantFacts = const <String>[],
    this.lastProcessedSequence = 0,
  });

  static const InjectedMemoryContext empty = InjectedMemoryContext();

  final String coreMemory;
  final String rollingSummary;
  final List<String> relevantFacts;
  final int lastProcessedSequence;

  bool get hasCoreMemory => coreMemory.trim().isNotEmpty;
  bool get hasRollingSummary => rollingSummary.trim().isNotEmpty;
  bool get hasFacts => relevantFacts.isNotEmpty;
  bool get isEmpty => !hasCoreMemory && !hasRollingSummary && !hasFacts;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InjectedMemoryContext &&
        other.coreMemory == coreMemory &&
        other.rollingSummary == rollingSummary &&
        listEquals(other.relevantFacts, relevantFacts) &&
        other.lastProcessedSequence == lastProcessedSequence;
  }

  @override
  int get hashCode => Object.hash(
    coreMemory,
    rollingSummary,
    Object.hashAll(relevantFacts),
    lastProcessedSequence,
  );
}

/// Summary of memory records rolled back when a conversation branch is edited
/// or truncated from a given message sequence.
class MemoryRollbackResult {
  const MemoryRollbackResult({
    this.factsRemoved = 0,
    this.summariesRemoved = 0,
    this.coreMemoryCleared = false,
    this.previousProcessedSequence = 0,
    this.newProcessedSequence = 0,
  });

  static const MemoryRollbackResult none = MemoryRollbackResult();

  final int factsRemoved;
  final int summariesRemoved;
  final bool coreMemoryCleared;
  final int previousProcessedSequence;
  final int newProcessedSequence;

  bool get didRollback =>
      factsRemoved > 0 ||
      summariesRemoved > 0 ||
      coreMemoryCleared ||
      newProcessedSequence < previousProcessedSequence;
}

/// Parsed output from a single background Fact Extraction + Rolling Summary job.
class MemoryExtractionOutput {
  const MemoryExtractionOutput({
    this.facts = const <String>[],
    this.rollingSummary = '',
  });

  final List<String> facts;
  final String rollingSummary;

  bool get isEmpty => facts.isEmpty && rollingSummary.trim().isEmpty;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MemoryExtractionOutput &&
        listEquals(other.facts, facts) &&
        other.rollingSummary == rollingSummary;
  }

  @override
  int get hashCode => Object.hash(Object.hashAll(facts), rollingSummary);
}
