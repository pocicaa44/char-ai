import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exceptions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../characters/domain/character_model.dart';
import '../../../memory/domain/memory_models.dart';
import '../../../profile/domain/user_profile_model.dart';
import '../../../settings/domain/router_settings_model.dart';
import '../../domain/chat_models.dart';
import '../../domain/response_sanitizer.dart';

/// Immutable UI state for a single character's persistent chat session.
class ChatUiState {
  const ChatUiState({
    this.isInitializing = true,
    this.character,
    this.session,
    this.messages = const <ChatMessageModel>[],
    this.isStreaming = false,
    this.isAwaitingFirstToken = false,
    this.streamingText = '',
    this.errorMessage,
    this.isMissingConfigError = false,
    this.isAuthError = false,
  });

  final bool isInitializing;
  final CharacterModel? character;
  final ChatSession? session;
  final List<ChatMessageModel> messages;
  final bool isStreaming;
  final bool isAwaitingFirstToken;
  final String streamingText;
  final String? errorMessage;
  final bool isMissingConfigError;
  final bool isAuthError;

  /// True when idle and at least one user turn exists to regenerate from.
  bool get canRegenerate =>
      !isInitializing &&
      !isStreaming &&
      character != null &&
      session != null &&
      messages.any((message) => message.isUser);

  /// True when the active error banner should offer a quick Settings button.
  bool get shouldOfferSettings => isMissingConfigError || isAuthError;

  ChatUiState copyWith({
    bool? isInitializing,
    CharacterModel? character,
    bool clearCharacter = false,
    ChatSession? session,
    bool clearSession = false,
    List<ChatMessageModel>? messages,
    bool? isStreaming,
    bool? isAwaitingFirstToken,
    String? streamingText,
    String? errorMessage,
    bool? isMissingConfigError,
    bool? isAuthError,
    bool clearError = false,
  }) {
    return ChatUiState(
      isInitializing: isInitializing ?? this.isInitializing,
      character: clearCharacter ? null : (character ?? this.character),
      session: clearSession ? null : (session ?? this.session),
      messages: messages ?? this.messages,
      isStreaming: isStreaming ?? this.isStreaming,
      isAwaitingFirstToken: isAwaitingFirstToken ?? this.isAwaitingFirstToken,
      streamingText: streamingText ?? this.streamingText,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isMissingConfigError: clearError
          ? false
          : (isMissingConfigError ?? this.isMissingConfigError),
      isAuthError: clearError ? false : (isAuthError ?? this.isAuthError),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatUiState &&
        other.isInitializing == isInitializing &&
        other.character == character &&
        other.session == session &&
        listEquals(other.messages, messages) &&
        other.isStreaming == isStreaming &&
        other.isAwaitingFirstToken == isAwaitingFirstToken &&
        other.streamingText == streamingText &&
        other.errorMessage == errorMessage &&
        other.isMissingConfigError == isMissingConfigError &&
        other.isAuthError == isAuthError;
  }

  @override
  int get hashCode => Object.hash(
    isInitializing,
    character,
    session,
    Object.hashAll(messages),
    isStreaming,
    isAwaitingFirstToken,
    streamingText,
    errorMessage,
    isMissingConfigError,
    isAuthError,
  );
}

/// Family provider scoping a leak-free [ChatController] per `characterId`.
final chatControllerProvider = NotifierProvider.autoDispose
    .family<ChatController, ChatUiState, String>(ChatController.new);

/// Manages chat session initialization, reactive message history, SSE streaming,
/// partial cancellation, regeneration, and reset for a single character.
class ChatController extends Notifier<ChatUiState> {
  ChatController(this.characterId);

  final String characterId;

  StreamSubscription<CharacterModel?>? _characterSub;
  StreamSubscription<List<ChatMessageModel>>? _messagesSub;
  StreamSubscription<String>? _sseSubscription;
  StringBuffer? _activeStreamBuffer;
  Timer? _streamFlushTimer;
  Future<void>? _initFuture;

  bool _isDisposed = false;
  bool _isSubmitting = false;
  bool _isStopping = false;
  bool _isFinalizingStream = false;
  bool _pendingMemoryResync = false;
  int _initGeneration = 0;
  int _chatEpoch = 0;
  int _activeStreamRunId = 0;

  void _cancelStreamFlushTimer() {
    _streamFlushTimer?.cancel();
    _streamFlushTimer = null;
  }

  static const ResponseSanitizer _responseSanitizer = ResponseSanitizer();
  static const Duration _streamFlushInterval = Duration(milliseconds: 48);

  String? _cachedPrefixCharName;
  RegExp? _cachedPrefixPattern;

  RegExp? _prefixPatternFor(String characterName) {
    final name = characterName.trim();
    if (name.isEmpty) {
      return null;
    }
    if (_cachedPrefixCharName != name) {
      _cachedPrefixCharName = name;
      _cachedPrefixPattern = RegExp(
        '^${RegExp.escape(name)}\\s*:\\s*',
        caseSensitive: false,
      );
    }
    return _cachedPrefixPattern;
  }

  /// Strips an accidental leading `"<CharacterName>:"` script prefix and any
  /// detected LLM gambling/ad spam tail from an assistant reply.
  String _normalizeAssistantText(String rawText, String characterName) {
    final sanitized = _responseSanitizer.sanitize(rawText).text;
    return _stripCharacterPrefix(sanitized, characterName);
  }

  String _stripCharacterPrefix(String text, String characterName) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }
    final prefixPattern = _prefixPatternFor(characterName);
    if (prefixPattern == null) {
      return trimmed;
    }
    return trimmed.replaceFirst(prefixPattern, '').trim();
  }

  List<ChatMessageModel> _appendMessageIfAbsent(
    List<ChatMessageModel> existing,
    ChatMessageModel added,
  ) {
    if (existing.any((m) => m.id == added.id)) {
      return existing;
    }
    return <ChatMessageModel>[...existing, added];
  }

  @override
  ChatUiState build() {
    _isDisposed = false;
    _isSubmitting = false;
    _isStopping = false;
    _isFinalizingStream = false;
    _pendingMemoryResync = false;
    final generation = ++_initGeneration;
    _chatEpoch++;
    _activeStreamRunId++;
    unawaited(_cancelAllSubscriptions());

    ref.onDispose(() {
      _isDisposed = true;
      _chatEpoch++;
      _activeStreamRunId++;
      unawaited(_cancelAllSubscriptions());
    });

    _initFuture = Future<void>.microtask(() => _initialize(generation));
    return const ChatUiState(isInitializing: true);
  }

  Future<void> _ensureInitialized() async {
    final pending = _initFuture;
    if (pending != null) {
      await pending;
    }
  }

  Future<void> _cancelAllSubscriptions() async {
    _cancelStreamFlushTimer();
    final sseSub = _sseSubscription;
    _sseSubscription = null;
    final msgSub = _messagesSub;
    _messagesSub = null;
    final charSub = _characterSub;
    _characterSub = null;

    await Future.wait(<Future<void>>[
      if (sseSub != null) sseSub.cancel(),
      if (msgSub != null) msgSub.cancel(),
      if (charSub != null) charSub.cancel(),
    ]);
  }

  Future<void> _initialize(int generation) async {
    if (_isDisposed || generation != _initGeneration) {
      return;
    }

    try {
      final characterRepo = ref.read(characterRepositoryProvider);
      final userProfileRepo = ref.read(userProfileRepositoryProvider);
      final chatRepo = ref.read(chatRepositoryProvider);

      // Fetch character and user persona concurrently to speed up chat launch.
      final initResults = await Future.wait<Object?>(<Future<Object?>>[
        characterRepo.getCharacterById(characterId),
        userProfileRepo.getProfile(),
      ]);
      if (_isDisposed || generation != _initGeneration) {
        return;
      }

      final character = initResults[0] as CharacterModel?;
      if (character == null) {
        state = state.copyWith(
          isInitializing: false,
          clearCharacter: true,
          clearSession: true,
          messages: const <ChatMessageModel>[],
          errorMessage: 'Character not found.',
          isMissingConfigError: false,
          isAuthError: false,
        );
        return;
      }

      final userProfile = initResults[1] as UserProfileModel;

      final session = await chatRepo.getOrCreateChatForCharacter(
        character,
        userProfile: userProfile,
      );
      if (_isDisposed || generation != _initGeneration) {
        return;
      }

      final initialMessages = await chatRepo.getMessages(session.id);
      if (_isDisposed || generation != _initGeneration) {
        return;
      }

      state = state.copyWith(
        isInitializing: false,
        character: character,
        session: session,
        messages: initialMessages,
        clearError: true,
      );

      _characterSub = characterRepo.watchCharacterById(characterId).listen((
        updatedCharacter,
      ) {
        if (_isDisposed || generation != _initGeneration) {
          return;
        }
        if (updatedCharacter == null) {
          _chatEpoch++;
          _activeStreamRunId++;
          _isFinalizingStream = false;
          _cancelStreamFlushTimer();
          final sseSub = _sseSubscription;
          _sseSubscription = null;
          if (sseSub != null) {
            unawaited(sseSub.cancel());
          }
          final msgSub = _messagesSub;
          _messagesSub = null;
          if (msgSub != null) {
            unawaited(msgSub.cancel());
          }
          state = state.copyWith(
            clearCharacter: true,
            clearSession: true,
            messages: const <ChatMessageModel>[],
            isStreaming: false,
            isAwaitingFirstToken: false,
            streamingText: '',
            clearError: true,
          );
        } else {
          state = state.copyWith(character: updatedCharacter);
        }
      });

      _messagesSub = chatRepo.watchMessages(session.id).listen((messages) {
        if (_isDisposed ||
            generation != _initGeneration ||
            _isFinalizingStream ||
            _isStopping) {
          return;
        }
        state = state.copyWith(messages: messages);
      });
    } catch (error) {
      if (_isDisposed || generation != _initGeneration) {
        return;
      }
      state = state.copyWith(
        isInitializing: false,
        errorMessage: 'Failed to load chat session: $error',
        isMissingConfigError: false,
        isAuthError: false,
      );
    }
  }

  String? _validateSettingsConfig(RouterSettingsModel settings) {
    if (!settings.isConfigured) {
      return const MissingApiConfigException().message;
    }
    try {
      ref.read(apiServiceProvider).buildChatCompletionsUri(settings.baseUrl);
    } on MissingApiConfigException catch (error) {
      return error.message;
    }
    return null;
  }

  /// Validates settings, persists [text] as a user message, and streams an AI
  /// assistant response.
  ///
  /// Returns `false` if validation or API configuration fails so the UI can
  /// preserve the user's draft input.
  Future<bool> sendMessage(String text) async {
    await _ensureInitialized();
    if (_isDisposed || state.isStreaming || _isSubmitting) {
      return false;
    }

    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return false;
    }

    final character = state.character;
    final session = state.session;
    if (character == null || session == null) {
      return false;
    }

    _isSubmitting = true;
    final epoch = _chatEpoch;
    var userMessagePersisted = false;

    try {
      // Load settings and user persona concurrently to minimize pre-flight wait.
      final settingsFuture = ref.read(settingsRepositoryProvider).getSettings();
      final userProfileFuture = ref
          .read(userProfileRepositoryProvider)
          .getProfile();
      final settings = await settingsFuture;
      if (_isDisposed || epoch != _chatEpoch) {
        return false;
      }

      final configError = _validateSettingsConfig(settings);
      if (configError != null) {
        state = state.copyWith(
          errorMessage: configError,
          isMissingConfigError: true,
          isAuthError: false,
        );
        return false;
      }

      final chatRepo = ref.read(chatRepositoryProvider);
      final latestCharFuture = ref
          .read(characterRepositoryProvider)
          .getCharacterById(characterId);
      final addedUserMessage = await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.user,
        content: trimmed,
      );
      userMessagePersisted = true;
      if (_isDisposed || epoch != _chatEpoch) {
        return true;
      }

      final latestCharacter = await latestCharFuture;
      final userProfile = await userProfileFuture;
      if (_isDisposed || epoch != _chatEpoch) {
        return true;
      }
      if (latestCharacter == null) {
        state = state.copyWith(
          clearCharacter: true,
          clearSession: true,
          messages: const <ChatMessageModel>[],
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          clearError: true,
        );
        return true;
      }

      final existingMessages = state.messages;
      final history = existingMessages.any((m) => m.id == addedUserMessage.id)
          ? existingMessages
          : <ChatMessageModel>[...existingMessages, addedUserMessage];

      state = state.copyWith(
        character: latestCharacter,
        messages: history,
        clearError: true,
      );

      await _startStreamingReply(
        character: latestCharacter,
        session: session,
        settings: settings,
        userProfile: userProfile,
        history: history,
        epoch: epoch,
      );
      return true;
    } catch (error) {
      if (!_isDisposed && epoch == _chatEpoch) {
        final described = _describeError(error);
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: described.message,
          isMissingConfigError: described.isMissingConfig,
          isAuthError: described.isAuthError,
        );
      }
      return userMessagePersisted;
    } finally {
      _isSubmitting = false;
    }
  }

  /// Cancels the active SSE stream, persists any non-empty partial assistant
  /// output, and restores idle state.
  Future<void> stopStreaming() async {
    if (_isDisposed ||
        !state.isStreaming ||
        _isStopping ||
        _isFinalizingStream) {
      return;
    }
    _isStopping = true;
    final epoch = _chatEpoch;
    try {
      _activeStreamRunId++;
      _cancelStreamFlushTimer();
      final sub = _sseSubscription;
      _sseSubscription = null;
      final buffered = _activeStreamBuffer?.toString() ?? '';
      _activeStreamBuffer = null;
      final partial = buffered.isNotEmpty ? buffered : state.streamingText;
      final session = state.session;
      final charName = state.character?.name ?? '';

      if (sub != null) {
        await sub.cancel();
      }
      if (_isDisposed || epoch != _chatEpoch) {
        return;
      }

      final trimmedPartial = _normalizeAssistantText(partial, charName);
      if (session != null && trimmedPartial.isNotEmpty) {
        final chatRepo = ref.read(chatRepositoryProvider);
        final savedPartial = await chatRepo.addMessage(
          chatId: session.id,
          role: ChatRole.assistant,
          content: trimmedPartial,
        );
        if (_isDisposed || epoch != _chatEpoch) {
          return;
        }
        state = state.copyWith(
          messages: _appendMessageIfAbsent(state.messages, savedPartial),
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
        );
      } else {
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
        );
      }
    } catch (error) {
      if (!_isDisposed && epoch == _chatEpoch) {
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: 'Failed to save stopped response: $error',
          isMissingConfigError: false,
          isAuthError: false,
        );
      }
    } finally {
      _isStopping = false;
    }
  }

  /// Regenerates the latest assistant reply (or retries after an error when
  /// the last message is already from the user) using the latest character
  /// persona, user profile, and conversation history.
  Future<void> regenerateLastResponse() async {
    await _ensureInitialized();
    if (_isDisposed ||
        state.isStreaming ||
        _isSubmitting ||
        !state.canRegenerate) {
      return;
    }

    final character = state.character;
    final session = state.session;
    if (character == null || session == null) {
      return;
    }

    _isSubmitting = true;
    final epoch = _chatEpoch;

    try {
      final userProfileFuture = ref
          .read(userProfileRepositoryProvider)
          .getProfile();
      final settings = await ref.read(settingsRepositoryProvider).getSettings();
      if (_isDisposed || epoch != _chatEpoch) {
        return;
      }

      final configError = _validateSettingsConfig(settings);
      if (configError != null) {
        state = state.copyWith(
          errorMessage: configError,
          isMissingConfigError: true,
          isAuthError: false,
        );
        return;
      }

      final characterRepo = ref.read(characterRepositoryProvider);
      final chatRepo = ref.read(chatRepositoryProvider);

      final latestCharacter = await characterRepo.getCharacterById(characterId);
      final userProfile = await userProfileFuture;
      if (_isDisposed || epoch != _chatEpoch) {
        return;
      }
      if (latestCharacter == null) {
        state = state.copyWith(
          clearCharacter: true,
          clearSession: true,
          messages: const <ChatMessageModel>[],
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          clearError: true,
        );
        return;
      }

      var history = await chatRepo.getMessages(session.id);
      if (_isDisposed || epoch != _chatEpoch) {
        return;
      }

      if (!history.any((message) => message.isUser)) {
        return;
      }

      if (history.isNotEmpty &&
          history.last.isAssistant &&
          history.take(history.length - 1).any((message) => message.isUser)) {
        await chatRepo.deleteMessage(history.last.id);
        if (_isDisposed || epoch != _chatEpoch) {
          return;
        }
        history = await chatRepo.getMessages(session.id);
        if (_isDisposed || epoch != _chatEpoch) {
          return;
        }
      }

      state = state.copyWith(
        character: latestCharacter,
        messages: history,
        clearError: true,
      );

      await _startStreamingReply(
        character: latestCharacter,
        session: session,
        settings: settings,
        userProfile: userProfile,
        history: history,
        epoch: epoch,
      );
    } catch (error) {
      if (!_isDisposed && epoch == _chatEpoch) {
        final described = _describeError(error);
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: described.message,
          isMissingConfigError: described.isMissingConfig,
          isAuthError: described.isAuthError,
        );
      }
    } finally {
      _isSubmitting = false;
    }
  }

  /// Updates a user-sent message, truncates all subsequent messages, rolls back
  /// any stored memory entries tied to the edited/deleted conversation branch,
  /// and immediately triggers a fresh AI response.
  ///
  /// Returns `false` if validation fails, the message is not user-authored,
  /// streaming is active, or API settings are unconfigured (leaving history
  /// untouched).
  Future<bool> editUserMessageAndRegenerate({
    required String messageId,
    required String newContent,
  }) async {
    await _ensureInitialized();
    if (_isDisposed ||
        state.isInitializing ||
        state.isStreaming ||
        _isSubmitting) {
      return false;
    }

    final trimmed = newContent.trim();
    if (trimmed.isEmpty) {
      return false;
    }

    final character = state.character;
    final session = state.session;
    if (character == null || session == null) {
      return false;
    }

    _isSubmitting = true;
    final epoch = _chatEpoch;
    var editPersisted = false;

    try {
      final settingsFuture = ref.read(settingsRepositoryProvider).getSettings();
      final userProfileFuture = ref
          .read(userProfileRepositoryProvider)
          .getProfile();
      final settings = await settingsFuture;
      if (_isDisposed || epoch != _chatEpoch) {
        return false;
      }

      // Validate API config before mutating or truncating saved messages.
      final configError = _validateSettingsConfig(settings);
      if (configError != null) {
        state = state.copyWith(
          errorMessage: configError,
          isMissingConfigError: true,
          isAuthError: false,
        );
        return false;
      }

      final characterRepo = ref.read(characterRepositoryProvider);
      final chatRepo = ref.read(chatRepositoryProvider);

      final latestCharacter = await characterRepo.getCharacterById(characterId);
      final userProfile = await userProfileFuture;
      if (_isDisposed || epoch != _chatEpoch) {
        return false;
      }
      if (latestCharacter == null) {
        state = state.copyWith(
          clearCharacter: true,
          clearSession: true,
          messages: const <ChatMessageModel>[],
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          clearError: true,
        );
        return false;
      }

      final existingMessages = await chatRepo.getMessages(session.id);
      if (_isDisposed || epoch != _chatEpoch) {
        return false;
      }

      ChatMessageModel? target;
      for (final msg in existingMessages) {
        if (msg.id == messageId) {
          target = msg;
          break;
        }
      }
      if (target == null ||
          !target.isUser ||
          target.content.trim() == trimmed) {
        return false;
      }

      _invalidateMemoryJobs(session.id);

      final edited = await chatRepo.editUserMessageAndTruncateAfter(
        chatId: session.id,
        messageId: messageId,
        newContent: trimmed,
      );
      editPersisted = true;
      if (_isDisposed || epoch != _chatEpoch) {
        return true;
      }

      final rollback = await _rollbackMemorySafely(
        chatId: session.id,
        fromSequence: edited.sequence,
      );
      if (rollback.didRollback) {
        _pendingMemoryResync = true;
      }
      if (_isDisposed || epoch != _chatEpoch) {
        return true;
      }

      final history = await chatRepo.getMessages(session.id);
      if (_isDisposed || epoch != _chatEpoch) {
        return true;
      }

      state = state.copyWith(
        character: latestCharacter,
        messages: history,
        clearError: true,
      );

      await _startStreamingReply(
        character: latestCharacter,
        session: session,
        settings: settings,
        userProfile: userProfile,
        history: history,
        epoch: epoch,
      );
      return true;
    } catch (error) {
      if (!_isDisposed && epoch == _chatEpoch) {
        final described = _describeError(error);
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: described.message,
          isMissingConfigError: described.isMissingConfig,
          isAuthError: described.isAuthError,
        );
      }
      return editPersisted;
    } finally {
      _isSubmitting = false;
    }
  }

  /// Cancels any active stream, clears all messages in the session, and
  /// re-inserts the character's formatted `firstMessage` when non-empty.
  Future<void> resetChat() async {
    await _ensureInitialized();
    if (_isDisposed) {
      return;
    }

    final resetEpoch = ++_chatEpoch;
    _activeStreamRunId++;
    _isFinalizingStream = false;
    _pendingMemoryResync = false;
    _cancelStreamFlushTimer();
    final sub = _sseSubscription;
    _sseSubscription = null;
    if (state.isStreaming) {
      state = state.copyWith(
        isStreaming: false,
        isAwaitingFirstToken: false,
        streamingText: '',
      );
    }
    if (sub != null) {
      await sub.cancel();
    }
    if (_isDisposed || resetEpoch != _chatEpoch) {
      return;
    }

    final session = state.session;
    if (session == null) {
      return;
    }
    _invalidateMemoryJobs(session.id);

    try {
      final resetResults = await Future.wait<Object?>(<Future<Object?>>[
        ref.read(characterRepositoryProvider).getCharacterById(characterId),
        ref.read(userProfileRepositoryProvider).getProfile(),
      ]);
      if (_isDisposed || resetEpoch != _chatEpoch) {
        return;
      }

      final latestCharacter =
          (resetResults[0] as CharacterModel?) ?? state.character;
      if (latestCharacter == null) {
        return;
      }
      final userProfile = resetResults[1] as UserProfileModel;

      final chatRepo = ref.read(chatRepositoryProvider);
      await chatRepo.resetChat(
        chatId: session.id,
        character: latestCharacter,
        userProfile: userProfile,
      );
      if (_isDisposed || resetEpoch != _chatEpoch) {
        return;
      }

      final freshMessages = await chatRepo.getMessages(session.id);
      if (_isDisposed || resetEpoch != _chatEpoch) {
        return;
      }

      state = state.copyWith(
        character: latestCharacter,
        messages: freshMessages,
        isStreaming: false,
        isAwaitingFirstToken: false,
        streamingText: '',
        clearError: true,
      );
    } catch (error) {
      if (!_isDisposed && resetEpoch == _chatEpoch) {
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: 'Failed to reset chat: $error',
          isMissingConfigError: false,
          isAuthError: false,
        );
      }
    }
  }

  /// Dismisses the active error banner.
  void clearError() {
    if (_isDisposed) {
      return;
    }
    state = state.copyWith(clearError: true);
  }

  Future<void> _startStreamingReply({
    required CharacterModel character,
    required ChatSession session,
    required RouterSettingsModel settings,
    required UserProfileModel userProfile,
    required List<ChatMessageModel> history,
    required int epoch,
  }) async {
    final streamRunId = ++_activeStreamRunId;
    _isFinalizingStream = false;
    _cancelStreamFlushTimer();
    final existingSub = _sseSubscription;
    _sseSubscription = null;
    if (existingSub != null) {
      await existingSub.cancel();
    }
    if (_isDisposed ||
        streamRunId != _activeStreamRunId ||
        epoch != _chatEpoch) {
      return;
    }

    state = state.copyWith(
      isStreaming: true,
      isAwaitingFirstToken: true,
      streamingText: '',
      clearError: true,
    );

    final Stream<String> stream;
    try {
      final promptBuilder = ref.read(promptBuilderProvider);
      final compression = settings.compressionMode;

      InjectedMemoryContext? memoryContext;
      if (settings.longTermMemoryEnabled) {
        memoryContext = await _retrieveMemorySafely(
          chatId: session.id,
          history: history,
          maxFacts: compression.maxInjectedFacts,
        );
        if (_isDisposed ||
            streamRunId != _activeStreamRunId ||
            epoch != _chatEpoch) {
          return;
        }
      }

      final payload = promptBuilder.buildMessagesPayload(
        character: character,
        userProfile: userProfile,
        history: history,
        appLanguage: settings.appLanguage,
        compression: compression,
        memoryContext: memoryContext,
      );
      final stopSequences = promptBuilder.buildStopSequences(
        character: character,
        userProfile: userProfile,
      );

      stream = ref
          .read(apiServiceProvider)
          .streamChatCompletion(
            settings: settings,
            messages: payload,
            temperature: AppConstants.defaultTemperature,
            maxTokens: compression.maxResponseTokens,
            stop: stopSequences,
          );
    } catch (error) {
      if (!_isDisposed &&
          streamRunId == _activeStreamRunId &&
          epoch == _chatEpoch) {
        final described = _describeError(error);
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: described.message,
          isMissingConfigError: described.isMissingConfig,
          isAuthError: described.isAuthError,
        );
      }
      return;
    }

    final buffer = StringBuffer();
    _activeStreamBuffer = buffer;
    final chatRepo = ref.read(chatRepositoryProvider);
    var hasEmittedFirstToken = false;

    void flushStreamingBuffer() {
      if (_isDisposed ||
          streamRunId != _activeStreamRunId ||
          epoch != _chatEpoch) {
        return;
      }
      final currentText = buffer.toString();
      final sanitized = _responseSanitizer.sanitize(currentText);
      if (sanitized.wasTruncated) {
        unawaited(
          _abortAndFinalizeSanitizedStream(
            session: session,
            characterName: character.name,
            cleanText: sanitized.text,
            streamRunId: streamRunId,
            epoch: epoch,
            buffer: buffer,
          ),
        );
        return;
      }
      state = state.copyWith(
        isStreaming: true,
        isAwaitingFirstToken: false,
        streamingText: _stripCharacterPrefix(sanitized.text, character.name),
      );
    }

    _sseSubscription = stream.listen(
      (chunk) {
        if (_isDisposed ||
            streamRunId != _activeStreamRunId ||
            epoch != _chatEpoch) {
          return;
        }
        if (chunk.isEmpty) {
          return;
        }
        buffer.write(chunk);

        if (!hasEmittedFirstToken) {
          hasEmittedFirstToken = true;
          flushStreamingBuffer();
          return;
        }
        _streamFlushTimer ??= Timer(_streamFlushInterval, () {
          _streamFlushTimer = null;
          flushStreamingBuffer();
        });
      },
      onError: (Object error, StackTrace stackTrace) async {
        if (_isDisposed ||
            streamRunId != _activeStreamRunId ||
            epoch != _chatEpoch) {
          return;
        }
        _cancelStreamFlushTimer();
        _isFinalizingStream = true;
        final finishToken = ++_activeStreamRunId;
        _sseSubscription = null;
        if (identical(_activeStreamBuffer, buffer)) {
          _activeStreamBuffer = null;
        }

        try {
          var partial = buffer.toString();
          if (partial.trim().isEmpty &&
              error is StreamInterruptedException &&
              error.partialContent != null) {
            partial = error.partialContent!;
          }

          List<ChatMessageModel>? refreshedMessages;
          final trimmedPartial = _normalizeAssistantText(
            partial,
            character.name,
          );
          if (trimmedPartial.isNotEmpty) {
            final savedPartial = await chatRepo.addMessage(
              chatId: session.id,
              role: ChatRole.assistant,
              content: trimmedPartial,
            );
            if (_isDisposed ||
                finishToken != _activeStreamRunId ||
                epoch != _chatEpoch) {
              return;
            }
            refreshedMessages = _appendMessageIfAbsent(
              state.messages,
              savedPartial,
            );
          }

          final described = _describeError(error);
          state = state.copyWith(
            messages: refreshedMessages ?? state.messages,
            isStreaming: false,
            isAwaitingFirstToken: false,
            streamingText: '',
            errorMessage: described.message,
            isMissingConfigError: described.isMissingConfig,
            isAuthError: described.isAuthError,
          );
        } catch (persistError) {
          if (!_isDisposed &&
              finishToken == _activeStreamRunId &&
              epoch == _chatEpoch) {
            final described = _describeError(error);
            state = state.copyWith(
              isStreaming: false,
              isAwaitingFirstToken: false,
              streamingText: '',
              errorMessage:
                  '${described.message} (Failed to save partial reply: $persistError)',
              isMissingConfigError: described.isMissingConfig,
              isAuthError: described.isAuthError,
            );
          }
        } finally {
          _isFinalizingStream = false;
        }
      },
      onDone: () async {
        if (_isDisposed ||
            streamRunId != _activeStreamRunId ||
            epoch != _chatEpoch) {
          return;
        }
        _cancelStreamFlushTimer();
        _isFinalizingStream = true;
        final finishToken = ++_activeStreamRunId;
        _sseSubscription = null;
        if (identical(_activeStreamBuffer, buffer)) {
          _activeStreamBuffer = null;
        }

        try {
          final fullText = _normalizeAssistantText(
            buffer.toString(),
            character.name,
          );
          if (fullText.isNotEmpty) {
            final savedReply = await chatRepo.addMessage(
              chatId: session.id,
              role: ChatRole.assistant,
              content: fullText,
            );
            if (_isDisposed ||
                finishToken != _activeStreamRunId ||
                epoch != _chatEpoch) {
              return;
            }
            state = state.copyWith(
              messages: _appendMessageIfAbsent(state.messages, savedReply),
              isStreaming: false,
              isAwaitingFirstToken: false,
              streamingText: '',
            );
            final forceMemoryResync = _pendingMemoryResync;
            _pendingMemoryResync = false;
            _scheduleBackgroundMemoryUpdate(
              session: session,
              character: character,
              userProfile: userProfile,
              settings: settings,
              force: forceMemoryResync,
            );
          } else {
            state = state.copyWith(
              isStreaming: false,
              isAwaitingFirstToken: false,
              streamingText: '',
              errorMessage: 'The AI returned an empty response.',
              isMissingConfigError: false,
              isAuthError: false,
            );
          }
        } catch (persistError) {
          if (!_isDisposed &&
              finishToken == _activeStreamRunId &&
              epoch == _chatEpoch) {
            state = state.copyWith(
              isStreaming: false,
              isAwaitingFirstToken: false,
              streamingText: '',
              errorMessage: 'Failed to save response: $persistError',
              isMissingConfigError: false,
              isAuthError: false,
            );
          }
        } finally {
          _isFinalizingStream = false;
        }
      },
      cancelOnError: true,
    );
  }

  /// Immediately stops an SSE stream the moment gambling/ad spam degeneration
  /// is detected, saving only the clean preceding dialogue (if any).
  Future<void> _abortAndFinalizeSanitizedStream({
    required ChatSession session,
    required String characterName,
    required String cleanText,
    required int streamRunId,
    required int epoch,
    required StringBuffer buffer,
  }) async {
    if (_isDisposed ||
        streamRunId != _activeStreamRunId ||
        epoch != _chatEpoch) {
      return;
    }

    _cancelStreamFlushTimer();
    _isFinalizingStream = true;
    final finishToken = ++_activeStreamRunId;
    final sub = _sseSubscription;
    _sseSubscription = null;
    if (identical(_activeStreamBuffer, buffer)) {
      _activeStreamBuffer = null;
    }

    try {
      if (sub != null) {
        await sub.cancel();
      }
      if (_isDisposed ||
          finishToken != _activeStreamRunId ||
          epoch != _chatEpoch) {
        return;
      }

      final normalized = _normalizeAssistantText(cleanText, characterName);
      if (normalized.isNotEmpty) {
        final chatRepo = ref.read(chatRepositoryProvider);
        final savedClean = await chatRepo.addMessage(
          chatId: session.id,
          role: ChatRole.assistant,
          content: normalized,
        );
        if (_isDisposed ||
            finishToken != _activeStreamRunId ||
            epoch != _chatEpoch) {
          return;
        }
        state = state.copyWith(
          messages: _appendMessageIfAbsent(state.messages, savedClean),
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
        );
      } else {
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: 'Blocked spam output from the AI model. Tap Retry or switch models in Settings.',
          isMissingConfigError: false,
          isAuthError: false,
        );
      }
    } catch (error) {
      if (!_isDisposed &&
          finishToken == _activeStreamRunId &&
          epoch == _chatEpoch) {
        state = state.copyWith(
          isStreaming: false,
          isAwaitingFirstToken: false,
          streamingText: '',
          errorMessage: 'Failed to save filtered response: $error',
          isMissingConfigError: false,
          isAuthError: false,
        );
      }
    } finally {
      _isFinalizingStream = false;
    }
  }

  String _buildMemoryRetrievalQuery(List<ChatMessageModel> history) {
    ChatMessageModel? latestUser;
    ChatMessageModel? previousTurn;
    for (var i = history.length - 1; i >= 0; i--) {
      final msg = history[i];
      if (latestUser == null && msg.isUser && msg.content.trim().isNotEmpty) {
        latestUser = msg;
      } else if (latestUser != null && msg.content.trim().isNotEmpty) {
        previousTurn = msg;
        break;
      }
    }

    final primary = latestUser?.content.trim() ?? '';
    if (primary.isEmpty) {
      return '';
    }
    // For ultra-short confirmations (e.g. "Iya nih" / "Sure"), fold in the
    // immediately preceding turn so selective memory retrieval keeps topic context.
    if (primary.length < 18 && previousTurn != null) {
      final prev = previousTurn.content.trim();
      final clippedPrev = prev.length > 160 ? prev.substring(0, 160) : prev;
      return '$primary $clippedPrev';
    }
    return primary;
  }

  Future<InjectedMemoryContext?> _retrieveMemorySafely({
    required String chatId,
    required List<ChatMessageModel> history,
    required int maxFacts,
  }) async {
    try {
      final queryText = _buildMemoryRetrievalQuery(history);
      final context = await ref
          .read(memoryRepositoryProvider)
          .retrieveRelevantContext(
            chatId: chatId,
            queryText: queryText,
            maxFacts: maxFacts,
          );
      return context.isEmpty ? null : context;
    } catch (_) {
      // Never block chat sending if local memory retrieval encounters an error.
      return null;
    }
  }

  Future<MemoryRollbackResult> _rollbackMemorySafely({
    required String chatId,
    required int fromSequence,
  }) async {
    try {
      return await ref
          .read(memoryRepositoryProvider)
          .rollbackFromSequence(chatId: chatId, fromSequence: fromSequence);
    } catch (_) {
      return MemoryRollbackResult.none;
    }
  }

  void _scheduleBackgroundMemoryUpdate({
    required ChatSession session,
    required CharacterModel character,
    required UserProfileModel userProfile,
    required RouterSettingsModel settings,
    bool force = false,
  }) {
    if (!settings.longTermMemoryEnabled || !settings.isConfigured) {
      return;
    }
    try {
      final manager = ref.read(memoryManagerProvider);
      unawaited(
        manager.processIfEligible(
          chatId: session.id,
          character: character,
          userProfile: userProfile,
          settings: settings,
          force: force,
        ),
      );
    } catch (_) {
      // Background memory extraction is strictly best-effort and non-blocking.
    }
  }

  void _invalidateMemoryJobs(String chatId) {
    try {
      ref.read(memoryManagerProvider).invalidateChat(chatId);
    } catch (_) {
      // Safe no-op if provider container has no memory backend attached.
    }
  }

  _DescribedError _describeError(Object error) {
    if (error is MissingApiConfigException) {
      return _DescribedError(
        message: error.message,
        isMissingConfig: true,
        isAuthError: false,
      );
    }
    if (error is ApiRequestException) {
      final isAuth = error.statusCode == 401 || error.statusCode == 403;
      return _DescribedError(
        message: error.message,
        isMissingConfig: false,
        isAuthError: isAuth,
      );
    }
    if (error is StreamInterruptedException) {
      return _DescribedError(
        message: error.message,
        isMissingConfig: false,
        isAuthError: false,
      );
    }
    if (error is AppException) {
      return _DescribedError(
        message: error.message,
        isMissingConfig: false,
        isAuthError: false,
      );
    }
    return _DescribedError(
      message: 'Failed to generate response: $error',
      isMissingConfig: false,
      isAuthError: false,
    );
  }
}

class _DescribedError {
  const _DescribedError({
    required this.message,
    required this.isMissingConfig,
    required this.isAuthError,
  });

  final String message;
  final bool isMissingConfig;
  final bool isAuthError;
}
