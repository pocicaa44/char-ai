import 'dart:async';
import 'dart:typed_data';

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/localization/app_language.dart';
import 'package:char_ai/features/characters/data/character_avatar_service.dart';
import 'package:char_ai/features/characters/data/character_json_file_service.dart';
import 'package:char_ai/features/characters/data/character_repository.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/chat_repository.dart';
import 'package:char_ai/features/chat/data/prompt_builder.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/data/memory_repository.dart';
import 'package:char_ai/features/memory/domain/memory_models.dart';
import 'package:char_ai/features/memory/domain/memory_retriever.dart';
import 'package:char_ai/features/profile/data/user_profile_repository.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/data/settings_repository.dart';
import 'package:char_ai/features/settings/domain/app_theme_mode.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';
import 'package:char_ai/features/settings/domain/token_compression_mode.dart';
import 'package:image_picker/image_picker.dart';

/// In-memory fake for [CharacterAvatarService] avoiding platform channels.
class FakeCharacterAvatarService extends CharacterAvatarService {
  FakeCharacterAvatarService({this.nextPickedPath});

  String? nextPickedPath;
  final List<ImageSource> pickSources = <ImageSource>[];
  final List<String> deletedPaths = <String>[];

  @override
  Future<String?> pickAndOptimizeAvatar({
    ImageSource source = ImageSource.gallery,
  }) async {
    pickSources.add(source);
    return nextPickedPath;
  }

  @override
  Future<void> deleteManagedAvatar(String? avatarPath) async {
    if (avatarPath != null && avatarPath.trim().isNotEmpty) {
      deletedPaths.add(avatarPath);
    }
  }
}

/// In-memory fake for [CharacterJsonFileService] avoiding native platform channels.
class FakeCharacterJsonFileService extends CharacterJsonFileService {
  FakeCharacterJsonFileService({
    this.nextPickedFile,
    this.pickError,
    this.saveError,
  });

  PickedJsonFile? nextPickedFile;
  Object? pickError;
  Object? saveError;

  int pickCallCount = 0;
  final List<({String fileName, Uint8List bytes})> savedTemplates =
      <({String fileName, Uint8List bytes})>[];

  @override
  Future<PickedJsonFile?> pickJsonFile() async {
    pickCallCount++;
    if (pickError != null) {
      throw pickError!;
    }
    return nextPickedFile;
  }

  @override
  Future<SavedTemplateResult> saveTemplateToDownloads({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (saveError != null) {
      throw saveError!;
    }
    savedTemplates.add((fileName: fileName, bytes: bytes));
    return SavedTemplateResult(
      fileName: fileName,
      location: 'Downloads/$fileName',
    );
  }
}

/// In-memory fake for [CharacterRepository] with reactive stream updates.
class FakeCharacterRepository implements CharacterRepository {
  FakeCharacterRepository({List<CharacterModel>? initialCharacters}) {
    if (initialCharacters != null) {
      for (final character in initialCharacters) {
        _characters[character.id] = character;
      }
    }
  }

  final Map<String, CharacterModel> _characters = <String, CharacterModel>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  final List<CharacterModel> createdCharacters = <CharacterModel>[];
  final List<CharacterModel> updatedCharacters = <CharacterModel>[];
  final List<String> deletedCharacterIds = <String>[];

  List<CharacterModel> _sortedSnapshot() {
    final list = _characters.values.toList(growable: false);
    list.sort((a, b) {
      final updatedCmp = b.updatedAt.compareTo(a.updatedAt);
      if (updatedCmp != 0) return updatedCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  void _notify() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  void dispose() {
    if (!_changes.isClosed) {
      _changes.close();
    }
  }

  @override
  Stream<List<CharacterModel>> watchAllCharacters() async* {
    yield _sortedSnapshot();
    yield* _changes.stream.map((_) => _sortedSnapshot());
  }

  @override
  Future<List<CharacterModel>> getAllCharacters() async {
    return _sortedSnapshot();
  }

  @override
  Stream<CharacterModel?> watchCharacterById(String id) async* {
    yield _characters[id];
    yield* _changes.stream.map((_) => _characters[id]);
  }

  @override
  Future<CharacterModel?> getCharacterById(String id) async {
    return _characters[id];
  }

  @override
  Future<CharacterModel> createCharacter({
    required String name,
    String? avatarPath,
    String description = '',
    String personality = '',
    String scenario = '',
    String speakingStyle = '',
    String firstMessage = '',
    String exampleDialogue = '',
    String language = AppConstants.defaultCharacterLanguage,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Character name cannot be empty');
    }

    final now = DateTime.now();
    final trimmedAvatar = avatarPath?.trim();
    final created = CharacterModel(
      id: 'char-${_nextId++}',
      name: normalizedName,
      avatarPath: (trimmedAvatar == null || trimmedAvatar.isEmpty)
          ? null
          : trimmedAvatar,
      description: description.trim(),
      personality: personality.trim(),
      scenario: scenario.trim(),
      speakingStyle: speakingStyle.trim(),
      firstMessage: firstMessage.trim(),
      exampleDialogue: exampleDialogue.trim(),
      language: CharacterLanguage.normalizeCode(language),
      createdAt: now,
      updatedAt: now,
    );
    _characters[created.id] = created;
    createdCharacters.add(created);
    _notify();
    return created;
  }

  @override
  Future<CharacterModel> updateCharacter(CharacterModel character) async {
    final normalizedName = character.name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(
        character.name,
        'character.name',
        'Character name cannot be empty',
      );
    }

    final now = DateTime.now();
    final trimmedAvatar = character.avatarPath?.trim();
    final normalizedAvatar = (trimmedAvatar == null || trimmedAvatar.isEmpty)
        ? null
        : trimmedAvatar;
    final updated = character.copyWith(
      name: normalizedName,
      avatarPath: normalizedAvatar,
      clearAvatarPath: normalizedAvatar == null,
      description: character.description.trim(),
      personality: character.personality.trim(),
      scenario: character.scenario.trim(),
      speakingStyle: character.speakingStyle.trim(),
      firstMessage: character.firstMessage.trim(),
      exampleDialogue: character.exampleDialogue.trim(),
      language: CharacterLanguage.normalizeCode(character.language),
      updatedAt: now,
    );
    _characters[updated.id] = updated;
    updatedCharacters.add(updated);
    _notify();
    return updated;
  }

  @override
  Future<void> deleteCharacter(String id) async {
    _characters.remove(id);
    deletedCharacterIds.add(id);
    _notify();
  }
}

/// In-memory fake for [ChatRepository] with reactive per-chat message streams.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({
    PromptBuilder? promptBuilder,
    Map<String, ChatSession>? initialSessions,
    Map<String, List<ChatMessageModel>>? initialMessages,
  }) : _promptBuilder = promptBuilder ?? const PromptBuilder() {
    if (initialSessions != null) {
      for (final session in initialSessions.values) {
        _sessionsByCharacterId[session.characterId] = session;
        _sessionsById[session.id] = session;
      }
    }
    if (initialMessages != null) {
      for (final entry in initialMessages.entries) {
        _messagesByChatId[entry.key] = List<ChatMessageModel>.of(entry.value);
      }
    }
  }

  final PromptBuilder _promptBuilder;
  final Map<String, ChatSession> _sessionsByCharacterId =
      <String, ChatSession>{};
  final Map<String, ChatSession> _sessionsById = <String, ChatSession>{};
  final Map<String, List<ChatMessageModel>> _messagesByChatId =
      <String, List<ChatMessageModel>>{};
  final StreamController<String> _messageChanges =
      StreamController<String>.broadcast();
  int _nextChatId = 1;
  int _nextMessageId = 1;

  int resetCallCount = 0;

  List<ChatMessageModel> _orderedMessages(String chatId) {
    final list = List<ChatMessageModel>.of(
      _messagesByChatId[chatId] ?? const <ChatMessageModel>[],
    );
    list.sort((a, b) {
      final seqCmp = a.sequence.compareTo(b.sequence);
      if (seqCmp != 0) return seqCmp;
      return a.createdAt.compareTo(b.createdAt);
    });
    return List<ChatMessageModel>.unmodifiable(list);
  }

  void _notifyMessages(String chatId) {
    if (!_messageChanges.isClosed) {
      _messageChanges.add(chatId);
    }
  }

  void dispose() {
    if (!_messageChanges.isClosed) {
      _messageChanges.close();
    }
  }

  @override
  Future<ChatSession> getOrCreateChatForCharacter(
    CharacterModel character, {
    UserProfileModel? userProfile,
  }) async {
    final existing = _sessionsByCharacterId[character.id];
    if (existing != null) {
      return existing;
    }

    final now = DateTime.now();
    final session = ChatSession(
      id: 'chat-${_nextChatId++}',
      characterId: character.id,
      title: character.name.trim(),
      createdAt: now,
      updatedAt: now,
    );
    _sessionsByCharacterId[character.id] = session;
    _sessionsById[session.id] = session;
    _messagesByChatId[session.id] = <ChatMessageModel>[];

    final greeting = _promptBuilder.formatFirstMessage(
      character: character,
      userProfile: userProfile,
    );
    if (greeting.isNotEmpty) {
      _messagesByChatId[session.id]!.add(
        ChatMessageModel(
          id: 'msg-${_nextMessageId++}',
          chatId: session.id,
          role: ChatRole.assistant,
          content: greeting,
          createdAt: now,
          sequence: 1,
        ),
      );
    }

    _notifyMessages(session.id);
    return session;
  }

  @override
  Future<ChatSession?> getChatForCharacter(String characterId) async {
    return _sessionsByCharacterId[characterId];
  }

  @override
  Stream<List<ChatMessageModel>> watchMessages(String chatId) async* {
    yield _orderedMessages(chatId);
    yield* _messageChanges.stream
        .where((changedChatId) => changedChatId == chatId)
        .map((_) => _orderedMessages(chatId));
  }

  @override
  Future<List<ChatMessageModel>> getMessages(String chatId) async {
    return _orderedMessages(chatId);
  }

  @override
  Future<ChatMessageModel> addMessage({
    required String chatId,
    required ChatRole role,
    required String content,
  }) async {
    final list = _messagesByChatId.putIfAbsent(
      chatId,
      () => <ChatMessageModel>[],
    );
    final nextSequence = list.isEmpty
        ? 1
        : list.map((m) => m.sequence).reduce((a, b) => a > b ? a : b) + 1;
    final now = DateTime.now();
    final message = ChatMessageModel(
      id: 'msg-${_nextMessageId++}',
      chatId: chatId,
      role: role,
      content: content,
      createdAt: now,
      sequence: nextSequence,
    );
    list.add(message);

    final session = _sessionsById[chatId];
    if (session != null) {
      final updated = session.copyWith(updatedAt: now);
      _sessionsById[chatId] = updated;
      _sessionsByCharacterId[updated.characterId] = updated;
    }

    _notifyMessages(chatId);
    return message;
  }

  @override
  Future<ChatMessageModel> editUserMessageAndTruncateAfter({
    required String chatId,
    required String messageId,
    required String newContent,
  }) async {
    final trimmed = newContent.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        newContent,
        'newContent',
        'Edited message content cannot be empty',
      );
    }

    final list = _messagesByChatId[chatId];
    if (list == null) {
      throw StateError('Message $messageId not found in chat $chatId.');
    }
    final index = list.indexWhere((m) => m.id == messageId);
    if (index == -1) {
      throw StateError('Message $messageId not found in chat $chatId.');
    }
    final target = list[index];
    if (!target.isUser) {
      throw StateError('Only user messages can be edited.');
    }

    final updated = target.copyWith(content: trimmed);
    list[index] = updated;
    list.removeWhere((m) => m.sequence > target.sequence);

    final session = _sessionsById[chatId];
    if (session != null) {
      final updatedSession = session.copyWith(updatedAt: DateTime.now());
      _sessionsById[chatId] = updatedSession;
      _sessionsByCharacterId[updatedSession.characterId] = updatedSession;
    }

    _notifyMessages(chatId);
    return updated;
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    for (final entry in _messagesByChatId.entries) {
      final before = entry.value.length;
      entry.value.removeWhere((m) => m.id == messageId);
      if (entry.value.length != before) {
        _notifyMessages(entry.key);
        return;
      }
    }
  }

  @override
  Future<void> resetChat({
    required String chatId,
    required CharacterModel character,
    UserProfileModel? userProfile,
  }) async {
    resetCallCount++;
    final now = DateTime.now();
    final fresh = <ChatMessageModel>[];
    final greeting = _promptBuilder.formatFirstMessage(
      character: character,
      userProfile: userProfile,
    );
    if (greeting.isNotEmpty) {
      fresh.add(
        ChatMessageModel(
          id: 'msg-${_nextMessageId++}',
          chatId: chatId,
          role: ChatRole.assistant,
          content: greeting,
          createdAt: now,
          sequence: 1,
        ),
      );
    }
    _messagesByChatId[chatId] = fresh;
    _notifyMessages(chatId);
  }
}

/// In-memory fake for [UserProfileRepository].
class FakeUserProfileRepository implements UserProfileRepository {
  FakeUserProfileRepository({UserProfileModel? initialProfile})
    : _profile =
          initialProfile ??
          UserProfileModel(
            id: 1,
            name: AppConstants.defaultUserName,
            personaContext: '',
            updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          );

  UserProfileModel _profile;
  final StreamController<UserProfileModel> _changes =
      StreamController<UserProfileModel>.broadcast();

  void dispose() {
    if (!_changes.isClosed) {
      _changes.close();
    }
  }

  @override
  Stream<UserProfileModel> watchProfile() async* {
    yield _profile;
    yield* _changes.stream;
  }

  @override
  Future<UserProfileModel> getProfile() async => _profile;

  @override
  Future<UserProfileModel> saveProfile({
    required String name,
    required String personaContext,
  }) async {
    final normalizedName = name.trim().isEmpty
        ? AppConstants.defaultUserName
        : name.trim();
    _profile = UserProfileModel(
      id: 1,
      name: normalizedName,
      personaContext: personaContext.trim(),
      updatedAt: DateTime.now(),
    );
    if (!_changes.isClosed) {
      _changes.add(_profile);
    }
    return _profile;
  }
}

/// In-memory fake for [SettingsRepository].
class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository({RouterSettingsModel? initialSettings})
    : _settings = initialSettings ?? const RouterSettingsModel();

  RouterSettingsModel _settings;
  final StreamController<RouterSettingsModel> _changes =
      StreamController<RouterSettingsModel>.broadcast();

  final List<RouterSettingsModel> savedSettingsHistory =
      <RouterSettingsModel>[];
  int clearApiKeyCallCount = 0;

  void dispose() {
    if (!_changes.isClosed) {
      _changes.close();
    }
  }

  @override
  Future<RouterSettingsModel> getSettings() async => _settings;

  @override
  Stream<RouterSettingsModel> watchSettings() async* {
    yield _settings;
    yield* _changes.stream;
  }

  @override
  Future<RouterSettingsModel> saveSettings({
    required String baseUrl,
    required String apiKey,
    required String modelId,
    String? appLanguage,
    String? tokenCompression,
    String? themeMode,
    bool? longTermMemoryEnabled,
    String? memoryModelId,
  }) async {
    _settings = RouterSettingsModel(
      baseUrl: baseUrl.trim(),
      apiKey: apiKey.trim(),
      modelId: modelId.trim(),
      appLanguage: appLanguage == null
          ? _settings.appLanguage
          : AppLanguage.fromCode(appLanguage).code,
      tokenCompression: tokenCompression == null
          ? _settings.tokenCompression
          : TokenCompressionMode.fromCode(tokenCompression).code,
      themeMode: themeMode == null
          ? _settings.themeMode
          : AppThemePreference.fromCode(themeMode).code,
      longTermMemoryEnabled:
          longTermMemoryEnabled ?? _settings.longTermMemoryEnabled,
      memoryModelId: memoryModelId == null
          ? _settings.memoryModelId
          : memoryModelId.trim(),
      updatedAt: DateTime.now(),
    );
    savedSettingsHistory.add(_settings);
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
    return _settings;
  }

  @override
  Future<RouterSettingsModel> saveLongTermMemoryEnabled(bool enabled) async {
    _settings = _settings.copyWith(
      longTermMemoryEnabled: enabled,
      updatedAt: DateTime.now(),
    );
    savedSettingsHistory.add(_settings);
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
    return _settings;
  }

  @override
  Future<RouterSettingsModel> saveAppLanguage(String appLanguage) async {
    _settings = _settings.copyWith(
      appLanguage: AppLanguage.fromCode(appLanguage).code,
      updatedAt: DateTime.now(),
    );
    savedSettingsHistory.add(_settings);
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
    return _settings;
  }

  @override
  Future<RouterSettingsModel> saveTokenCompression(
    String tokenCompression,
  ) async {
    _settings = _settings.copyWith(
      tokenCompression: TokenCompressionMode.fromCode(tokenCompression).code,
      updatedAt: DateTime.now(),
    );
    savedSettingsHistory.add(_settings);
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
    return _settings;
  }

  @override
  Future<RouterSettingsModel> saveThemeMode(String themeMode) async {
    _settings = _settings.copyWith(
      themeMode: AppThemePreference.fromCode(themeMode).code,
      updatedAt: DateTime.now(),
    );
    savedSettingsHistory.add(_settings);
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
    return _settings;
  }

  @override
  Future<void> clearApiKey() async {
    clearApiKeyCallCount++;
    _settings = _settings.copyWith(apiKey: '');
    if (!_changes.isClosed) {
      _changes.add(_settings);
    }
  }
}

/// In-memory fake for [MemoryRepository] with reactive streams and selective
/// retrieval powered by [MemoryRetriever].
class FakeMemoryRepository implements MemoryRepository {
  FakeMemoryRepository({MemoryRetriever? retriever, this.fts5Available = true})
    : _retriever = retriever ?? const MemoryRetriever();

  final MemoryRetriever _retriever;
  final bool fts5Available;

  final Map<String, ChatMemoryStateModel> _states =
      <String, ChatMemoryStateModel>{};
  final Map<String, List<MemorySummaryModel>> _summaries =
      <String, List<MemorySummaryModel>>{};
  final Map<String, List<MemoryFactModel>> _facts =
      <String, List<MemoryFactModel>>{};
  final StreamController<String> _changes =
      StreamController<String>.broadcast();
  int _nextId = 1;

  void _notify(String chatId) {
    if (!_changes.isClosed) {
      _changes.add(chatId);
    }
  }

  void dispose() {
    if (!_changes.isClosed) {
      _changes.close();
    }
  }

  @override
  bool get isFts5Available => fts5Available;

  @override
  Future<ChatMemoryStateModel> getMemoryState(String chatId) async {
    return _states[chatId] ?? ChatMemoryStateModel.empty(chatId);
  }

  @override
  Stream<ChatMemoryStateModel> watchMemoryState(String chatId) async* {
    yield await getMemoryState(chatId);
    yield* _changes.stream
        .where((id) => id == chatId)
        .asyncMap((_) => getMemoryState(chatId));
  }

  @override
  Future<List<MemorySummaryModel>> getSummaries(String chatId) async {
    final list = List<MemorySummaryModel>.of(
      _summaries[chatId] ?? const <MemorySummaryModel>[],
    )..sort((a, b) => a.endSequence.compareTo(b.endSequence));
    return List<MemorySummaryModel>.unmodifiable(list);
  }

  @override
  Stream<List<MemorySummaryModel>> watchSummaries(String chatId) async* {
    yield await getSummaries(chatId);
    yield* _changes.stream
        .where((id) => id == chatId)
        .asyncMap((_) => getSummaries(chatId));
  }

  @override
  Future<List<MemoryFactModel>> getFacts(String chatId) async {
    final list = List<MemoryFactModel>.of(
      _facts[chatId] ?? const <MemoryFactModel>[],
    )..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List<MemoryFactModel>.unmodifiable(list);
  }

  @override
  Stream<List<MemoryFactModel>> watchFacts(String chatId) async* {
    yield await getFacts(chatId);
    yield* _changes.stream
        .where((id) => id == chatId)
        .asyncMap((_) => getFacts(chatId));
  }

  @override
  Stream<ChatMemorySnapshot> watchSnapshot(String chatId) async* {
    yield ChatMemorySnapshot(
      state: await getMemoryState(chatId),
      summaries: await getSummaries(chatId),
      facts: await getFacts(chatId),
    );
    yield* _changes.stream.where((id) => id == chatId).asyncMap((_) async {
      return ChatMemorySnapshot(
        state: await getMemoryState(chatId),
        summaries: await getSummaries(chatId),
        facts: await getFacts(chatId),
      );
    });
  }

  @override
  Future<InjectedMemoryContext> retrieveRelevantContext({
    required String chatId,
    required String queryText,
    int maxFacts = AppConstants.memoryMaxInjectedFacts,
  }) async {
    final state = await getMemoryState(chatId);
    final summaries = await getSummaries(chatId);
    final facts = await getFacts(chatId);
    final ranked = _retriever.rankFacts(
      queryText: queryText,
      candidates: facts,
      maxResults: maxFacts,
    );
    return InjectedMemoryContext(
      coreMemory: state.coreMemory.trim(),
      rollingSummary: summaries.map((s) => s.summary.trim()).join(' ').trim(),
      relevantFacts: ranked.map((f) => f.content).toList(growable: false),
      lastProcessedSequence: state.lastProcessedSequence,
    );
  }

  @override
  Future<int> saveExtractionBatch({
    required String chatId,
    required List<String> newFacts,
    required String rollingSummary,
    required int startSequence,
    required int endSequence,
  }) async {
    final now = DateTime.now();
    var inserted = 0;
    final factList = _facts.putIfAbsent(chatId, () => <MemoryFactModel>[]);
    for (final raw in newFacts) {
      final content = raw.trim();
      if (content.isEmpty) continue;
      if (_retriever.isNearDuplicate(content, factList.map((f) => f.content))) {
        continue;
      }
      factList.add(
        MemoryFactModel(
          id: 'fact-${_nextId++}',
          chatId: chatId,
          content: content,
          normalizedContent: _retriever.normalizeForDedup(content),
          searchTokens: _retriever.buildSearchTokens(content),
          sourceSequence: endSequence,
          createdAt: now,
          updatedAt: now,
        ),
      );
      inserted++;
    }

    if (rollingSummary.trim().isNotEmpty) {
      _summaries
          .putIfAbsent(chatId, () => <MemorySummaryModel>[])
          .add(
            MemorySummaryModel(
              id: 'sum-${_nextId++}',
              chatId: chatId,
              summary: rollingSummary.trim(),
              startSequence: startSequence,
              endSequence: endSequence,
              createdAt: now,
            ),
          );
    }

    final prev = _states[chatId];
    final nextSeq = prev != null && prev.lastProcessedSequence > endSequence
        ? prev.lastProcessedSequence
        : endSequence;
    _states[chatId] = ChatMemoryStateModel(
      chatId: chatId,
      coreMemory: prev?.coreMemory ?? '',
      lastProcessedSequence: nextSeq,
      updatedAt: now,
    );
    _notify(chatId);
    return inserted;
  }

  @override
  Future<void> applyHierarchicalCompression({
    required String chatId,
    required String compressedCoreMemory,
    required List<String> mergedSummaryIds,
  }) async {
    final now = DateTime.now();
    final prev = _states[chatId];
    _states[chatId] = ChatMemoryStateModel(
      chatId: chatId,
      coreMemory: compressedCoreMemory.trim(),
      lastProcessedSequence: prev?.lastProcessedSequence ?? 0,
      updatedAt: now,
    );
    _summaries[chatId]?.removeWhere((s) => mergedSummaryIds.contains(s.id));
    _notify(chatId);
  }

  @override
  Future<MemoryFactModel?> addManualFact({
    required String chatId,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return null;
    final factList = _facts.putIfAbsent(chatId, () => <MemoryFactModel>[]);
    if (_retriever.isNearDuplicate(trimmed, factList.map((f) => f.content))) {
      return null;
    }
    final now = DateTime.now();
    final created = MemoryFactModel(
      id: 'fact-${_nextId++}',
      chatId: chatId,
      content: trimmed,
      normalizedContent: _retriever.normalizeForDedup(trimmed),
      searchTokens: _retriever.buildSearchTokens(trimmed),
      createdAt: now,
      updatedAt: now,
    );
    factList.add(created);
    _notify(chatId);
    return created;
  }

  @override
  Future<void> deleteFact(String factId) async {
    for (final entry in _facts.entries) {
      final before = entry.value.length;
      entry.value.removeWhere((f) => f.id == factId);
      if (entry.value.length != before) {
        _notify(entry.key);
        return;
      }
    }
  }

  @override
  Future<MemoryRollbackResult> rollbackFromSequence({
    required String chatId,
    required int fromSequence,
  }) async {
    if (fromSequence <= 0) {
      return MemoryRollbackResult.none;
    }

    final prevState = _states[chatId];
    final prevProcessed = prevState?.lastProcessedSequence ?? 0;
    final existingCore = prevState?.coreMemory.trim() ?? '';
    final summaryList = _summaries[chatId] ?? <MemorySummaryModel>[];
    final coreCoveredThrough = existingCore.isEmpty
        ? 0
        : (summaryList.isNotEmpty
              ? summaryList
                        .map((s) => s.startSequence)
                        .reduce((a, b) => a < b ? a : b) -
                    1
              : prevProcessed);
    final coreInvalidated =
        existingCore.isNotEmpty && fromSequence <= coreCoveredThrough;

    final affectedSummaries = summaryList
        .where((s) => s.endSequence >= fromSequence)
        .toList(growable: false);
    final factList = _facts[chatId] ?? <MemoryFactModel>[];
    final affectedFacts = factList
        .where((f) => f.sourceSequence >= fromSequence)
        .toList(growable: false);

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

    factList.removeWhere((f) => f.sourceSequence >= fromSequence);
    summaryList.removeWhere((s) => s.endSequence >= fromSequence);
    if (prevState != null) {
      _states[chatId] = ChatMemoryStateModel(
        chatId: chatId,
        coreMemory: coreInvalidated ? '' : prevState.coreMemory,
        lastProcessedSequence: nextProcessed,
        updatedAt: DateTime.now(),
      );
    }

    _notify(chatId);
    return MemoryRollbackResult(
      factsRemoved: affectedFacts.length,
      summariesRemoved: affectedSummaries.length,
      coreMemoryCleared: coreInvalidated,
      previousProcessedSequence: prevProcessed,
      newProcessedSequence: nextProcessed,
    );
  }

  @override
  Future<void> clearMemoryForChat(String chatId) async {
    _facts.remove(chatId);
    _summaries.remove(chatId);
    _states.remove(chatId);
    _notify(chatId);
  }
}
