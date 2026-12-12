import '../../../core/constants/app_constants.dart';
import '../../characters/domain/character_model.dart';
import '../../chat/data/api_service.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/data/prompt_builder.dart';
import '../../chat/domain/chat_models.dart';
import '../../profile/domain/user_profile_model.dart';
import '../../settings/domain/router_settings_model.dart';
import '../domain/memory_models.dart';
import '../domain/memory_prompt_templates.dart';
import 'memory_repository.dart';

/// Outcome of a background Long-Term Memory extraction / compression job.
enum MemoryJobStatus {
  skippedDisabled,
  skippedUnconfigured,
  skippedBusy,
  skippedCooldown,
  skippedNotEnoughMessages,
  discardedStale,
  completed,
  failed,
}

/// Structured result reported by [MemoryManager.processIfEligible].
class MemoryJobResult {
  const MemoryJobResult({
    required this.status,
    this.factsAdded = 0,
    this.summaryAdded = false,
    this.coreCompressed = false,
    this.errorMessage,
  });

  final MemoryJobStatus status;
  final int factsAdded;
  final bool summaryAdded;
  final bool coreCompressed;
  final String? errorMessage;

  bool get didUpdate => factsAdded > 0 || summaryAdded || coreCompressed;
}

/// Asynchronous background orchestrator for Hybrid Long-Term Memory:
///
/// 1. Every [extractionInterval] (default 10) new unprocessed messages, invokes
///    the user's configured lightweight memory model (or primary model) to
///    extract permanent facts (`NONE` if none) and a concise Rolling Summary.
/// 2. Whenever [hierarchicalMergeThreshold] (default 4, within 3–5) rolling
///    summaries accumulate, merges them with existing Core Memory into 1 dense
///    paragraph (≤ 150 tokens) and deletes the merged short summaries.
/// 3. Guards every chat against concurrent runs, stale results after chat reset
///    / memory clear, and transient API errors (with short per-chat backoff).
class MemoryManager {
  MemoryManager({
    required MemoryRepository memoryRepository,
    required ChatRepository chatRepository,
    required ApiService apiService,
    PromptBuilder? promptBuilder,
    MemoryPromptTemplates? templates,
    this.extractionInterval = AppConstants.memoryExtractionInterval,
    this.extractionBatchSize = AppConstants.memoryExtractionBatchSize,
    this.hierarchicalMergeThreshold =
        AppConstants.memoryHierarchicalMergeThreshold,
    this.failureCooldown = const Duration(seconds: 60),
  }) : _memoryRepo = memoryRepository,
       _chatRepo = chatRepository,
       _api = apiService,
       _promptBuilder = promptBuilder ?? const PromptBuilder(),
       _templates = templates ?? const MemoryPromptTemplates();

  final MemoryRepository _memoryRepo;
  final ChatRepository _chatRepo;
  final ApiService _api;
  final PromptBuilder _promptBuilder;
  final MemoryPromptTemplates _templates;

  final int extractionInterval;
  final int extractionBatchSize;
  final int hierarchicalMergeThreshold;
  final Duration failureCooldown;

  final Set<String> _activeChats = <String>{};
  final Map<String, int> _chatEpochs = <String, int>{};
  final Map<String, DateTime> _cooldownUntil = <String, DateTime>{};

  /// Returns `true` if a background memory job is currently running for [chatId].
  bool isProcessing(String chatId) => _activeChats.contains(chatId);

  /// Invalidates any in-flight background extraction for [chatId] (called on
  /// Reset Chat, Clear Memory, or Character Deletion) so stale responses can
  /// never be written back into a freshly cleared session.
  void invalidateChat(String chatId) {
    _chatEpochs[chatId] = (_chatEpochs[chatId] ?? 0) + 1;
    _cooldownUntil.remove(chatId);
  }

  /// Checks whether [chatId] has reached the unprocessed message threshold and
  /// runs background Fact Extraction + Rolling Summary + optional Hierarchical
  /// Core Memory compression.
  ///
  /// When [force] is `true` (manual "Sync Memory Now" trigger), runs as long as
  /// at least 2 unprocessed messages exist, bypassing the 10-message interval and
  /// failure cooldown.
  Future<MemoryJobResult> processIfEligible({
    required String chatId,
    required CharacterModel character,
    required UserProfileModel userProfile,
    required RouterSettingsModel settings,
    bool force = false,
  }) async {
    if (!force && !settings.longTermMemoryEnabled) {
      return const MemoryJobResult(status: MemoryJobStatus.skippedDisabled);
    }
    if (!settings.isConfigured) {
      return const MemoryJobResult(status: MemoryJobStatus.skippedUnconfigured);
    }
    if (_activeChats.contains(chatId)) {
      return const MemoryJobResult(status: MemoryJobStatus.skippedBusy);
    }

    final cooldown = _cooldownUntil[chatId];
    if (!force && cooldown != null && DateTime.now().isBefore(cooldown)) {
      return const MemoryJobResult(status: MemoryJobStatus.skippedCooldown);
    }

    _activeChats.add(chatId);
    final jobEpoch = _chatEpochs[chatId] ?? 0;

    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        _chatRepo.getMessages(chatId),
        _memoryRepo.getMemoryState(chatId),
      ]);
      if (_isStale(chatId, jobEpoch)) {
        return const MemoryJobResult(status: MemoryJobStatus.discardedStale);
      }

      final allMessages = results[0] as List<ChatMessageModel>;
      final memState = results[1] as ChatMemoryStateModel;
      final lastProcessedSeq = memState.lastProcessedSequence;

      final unprocessed = allMessages
          .where(
            (m) =>
                m.sequence > lastProcessedSeq &&
                m.content.trim().isNotEmpty &&
                !m.isSystem,
          )
          .toList(growable: false);

      final minRequired = force ? 2 : extractionInterval;
      if (unprocessed.length < minRequired) {
        return const MemoryJobResult(
          status: MemoryJobStatus.skippedNotEnoughMessages,
        );
      }

      // Take the oldest bounded chunk so background prompts stay fast and cheap.
      final batch = unprocessed.length > extractionBatchSize
          ? unprocessed.sublist(0, extractionBatchSize)
          : unprocessed;

      final effectiveLang = _promptBuilder.resolveEffectiveLanguageCode(
        character: character,
        appLanguage: settings.appLanguage,
      );
      final charName = character.name.trim();
      final userName = userProfile.name.trim();
      final memoryModel = settings.effectiveMemoryModelId;

      final extractionMessages = _templates.buildExtractionMessages(
        messages: batch,
        charName: charName,
        userName: userName,
        languageCode: effectiveLang,
      );

      final rawExtraction = await _api.createChatCompletion(
        settings: settings,
        messages: extractionMessages,
        modelOverride: memoryModel,
        temperature: 0.2,
        maxTokens: AppConstants.memoryExtractionMaxTokens,
      );
      if (_isStale(chatId, jobEpoch)) {
        return const MemoryJobResult(status: MemoryJobStatus.discardedStale);
      }

      final parsed = _templates.parseExtractionResponse(rawExtraction);
      final factsAdded = await _memoryRepo.saveExtractionBatch(
        chatId: chatId,
        newFacts: parsed.facts,
        rollingSummary: parsed.rollingSummary,
        startSequence: batch.first.sequence,
        endSequence: batch.last.sequence,
      );
      if (_isStale(chatId, jobEpoch)) {
        return const MemoryJobResult(status: MemoryJobStatus.discardedStale);
      }

      var coreCompressed = false;
      final summaries = await _memoryRepo.getSummaries(chatId);
      if (!_isStale(chatId, jobEpoch) &&
          summaries.length >= hierarchicalMergeThreshold) {
        final currentState = await _memoryRepo.getMemoryState(chatId);
        final compressionMessages = _templates.buildCoreCompressionMessages(
          existingCoreMemory: currentState.coreMemory,
          rollingSummaries: summaries
              .map((s) => s.summary)
              .toList(growable: false),
          charName: charName,
          userName: userName,
          languageCode: effectiveLang,
        );

        final rawCore = await _api.createChatCompletion(
          settings: settings,
          messages: compressionMessages,
          modelOverride: memoryModel,
          temperature: 0.2,
          maxTokens: AppConstants.memoryCoreMaxTokens,
        );
        if (_isStale(chatId, jobEpoch)) {
          return const MemoryJobResult(status: MemoryJobStatus.discardedStale);
        }

        final compressedCore = _templates.parseCoreCompressionResponse(rawCore);
        if (compressedCore.isNotEmpty) {
          await _memoryRepo.applyHierarchicalCompression(
            chatId: chatId,
            compressedCoreMemory: compressedCore,
            mergedSummaryIds: summaries
                .map((s) => s.id)
                .toList(growable: false),
          );
          coreCompressed = true;
        }
      }

      _cooldownUntil.remove(chatId);
      return MemoryJobResult(
        status: MemoryJobStatus.completed,
        factsAdded: factsAdded,
        summaryAdded: parsed.rollingSummary.isNotEmpty,
        coreCompressed: coreCompressed,
      );
    } catch (error) {
      _cooldownUntil[chatId] = DateTime.now().add(failureCooldown);
      return MemoryJobResult(
        status: MemoryJobStatus.failed,
        errorMessage: error.toString(),
      );
    } finally {
      _activeChats.remove(chatId);
    }
  }

  bool _isStale(String chatId, int jobEpoch) {
    return (_chatEpochs[chatId] ?? 0) != jobEpoch;
  }
}
