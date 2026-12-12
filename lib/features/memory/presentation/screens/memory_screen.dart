import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../characters/domain/character_model.dart';
import '../../../profile/domain/user_profile_model.dart';
import '../../../settings/domain/router_settings_model.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/memory_manager.dart';
import '../../domain/memory_models.dart';
import '../providers/memory_providers.dart';

/// Neobrutalist Memory Inspector screen letting the user inspect and manage a
/// character's Hybrid Long-Term Memory (Core Memory, Rolling Summaries, and
/// Fact Book), manually trigger extraction, add custom facts, or clear memory.
class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({
    super.key,
    required this.characterId,
    required this.chatId,
    required this.characterName,
  });

  final String characterId;
  final String chatId;
  final String characterName;

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  final _factController = TextEditingController();
  bool _isSyncing = false;
  bool _isAddingFact = false;

  @override
  void dispose() {
    _factController.dispose();
    super.dispose();
  }

  Future<void> _syncNow() async {
    if (_isSyncing) {
      return;
    }
    setState(() {
      _isSyncing = true;
    });

    try {
      final results = await Future.wait<Object?>(<Future<Object?>>[
        ref
            .read(characterRepositoryProvider)
            .getCharacterById(widget.characterId),
        ref.read(userProfileRepositoryProvider).getProfile(),
        ref.read(settingsRepositoryProvider).getSettings(),
      ]);
      if (!mounted) {
        return;
      }

      final character = results[0] as CharacterModel?;
      final userProfile = results[1] as UserProfileModel;
      final settings = results[2] as RouterSettingsModel;
      final strings = ref.read(appStringsProvider);

      if (character == null) {
        showBrutalSnackBar(
          context,
          strings.characterUnavailable,
          isError: true,
        );
        return;
      }
      if (!settings.isConfigured) {
        showBrutalSnackBar(
          context,
          strings.memorySyncNeedsConfigSnackbar,
          isError: true,
        );
        return;
      }

      final outcome = await ref
          .read(memoryManagerProvider)
          .processIfEligible(
            chatId: widget.chatId,
            character: character,
            userProfile: userProfile,
            settings: settings,
            force: true,
          );
      if (!mounted) {
        return;
      }

      switch (outcome.status) {
        case MemoryJobStatus.completed:
          showBrutalSnackBar(
            context,
            strings.memorySyncedSnackbar(
              outcome.factsAdded,
              outcome.summaryAdded,
              outcome.coreCompressed,
            ),
          );
        case MemoryJobStatus.skippedNotEnoughMessages:
          showBrutalSnackBar(context, strings.memoryNothingToSyncSnackbar);
        case MemoryJobStatus.skippedUnconfigured:
          showBrutalSnackBar(
            context,
            strings.memorySyncNeedsConfigSnackbar,
            isError: true,
          );
        case MemoryJobStatus.failed:
          showBrutalSnackBar(
            context,
            strings.memorySyncFailedSnackbar(
              outcome.errorMessage ?? 'Unknown error',
            ),
            isError: true,
          );
        case MemoryJobStatus.skippedDisabled:
        case MemoryJobStatus.skippedBusy:
        case MemoryJobStatus.skippedCooldown:
        case MemoryJobStatus.discardedStale:
          break;
      }
    } catch (error) {
      if (mounted) {
        final strings = ref.read(appStringsProvider);
        showBrutalSnackBar(
          context,
          strings.memorySyncFailedSnackbar('$error'),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  Future<void> _addManualFact() async {
    final text = _factController.text.trim();
    if (text.isEmpty || _isAddingFact) {
      return;
    }

    setState(() {
      _isAddingFact = true;
    });
    try {
      final inserted = await ref
          .read(memoryRepositoryProvider)
          .addManualFact(chatId: widget.chatId, content: text);
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      if (inserted != null) {
        _factController.clear();
        showBrutalSnackBar(context, strings.factAddedSnackbar);
      } else {
        showBrutalSnackBar(context, strings.factDuplicateSnackbar);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAddingFact = false;
        });
      }
    }
  }

  Future<void> _deleteFact(String factId) async {
    await ref.read(memoryRepositoryProvider).deleteFact(factId);
  }

  Future<void> _confirmClearMemory() async {
    final strings = ref.read(appStringsProvider);
    final tokens = context.brutal;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return BrutalDialog(
          title: strings.clearMemoryTitle,
          content: strings.clearMemoryConfirm(widget.characterName),
          accentHeaderColor: tokens.dangerRed,
          actions: <Widget>[
            BrutalButton(
              label: strings.cancel,
              variant: BrutalButtonVariant.surface,
              haptic: BrutalHaptic.selection,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            BrutalButton(
              key: const Key('confirm_clear_memory_button'),
              label: strings.clearMemoryAction,
              variant: BrutalButtonVariant.danger,
              haptic: BrutalHaptic.medium,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      ref.read(memoryManagerProvider).invalidateChat(widget.chatId);
      await ref
          .read(memoryRepositoryProvider)
          .clearMemoryForChat(widget.chatId);
      if (mounted) {
        showBrutalSnackBar(context, strings.memoryClearedSnackbar);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;
    final snapshotAsync = ref.watch(chatMemorySnapshotProvider(widget.chatId));
    final messagesAsync = ref.watch(memoryChatMessagesProvider(widget.chatId));
    final settings = ref.watch(routerSettingsProvider).value;
    final memoryEnabled =
        settings?.longTermMemoryEnabled ??
        AppConstants.defaultLongTermMemoryEnabled;
    final hasFts5 = ref.read(memoryRepositoryProvider).isFts5Available;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.memoryScreenTitle(widget.characterName)),
        actions: <Widget>[
          BrutalIconButton(
            key: const Key('memory_clear_button'),
            tooltip: strings.clearMemoryAction,
            icon: Icons.delete_sweep_rounded,
            iconColor: tokens.errorText,
            onPressed: _isSyncing ? null : _confirmClearMemory,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: BrutalSurface(
              padding: const EdgeInsets.all(18),
              child: Text(
                '$error',
                style: BrutalTypography.bodyDefault(tokens.inkPrimary),
              ),
            ),
          ),
        ),
        data: (snapshot) {
          final messages = messagesAsync.value ?? const [];
          final unprocessedCount = messages
              .where(
                (m) =>
                    m.sequence > snapshot.state.lastProcessedSequence &&
                    !m.isSystem &&
                    m.content.trim().isNotEmpty,
              )
              .length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              if (!memoryEnabled) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 14),
                  child: BrutalSurface(
                    color: tokens.accentYellow,
                    shadowOffset: BrutalConstants.sMd,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.memoryDisabledBanner,
                          style: BrutalTypography.captionMeta(
                            tokens.onAccentInk,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        BrutalButton(
                          label: strings.openSettings,
                          icon: Icons.settings_rounded,
                          variant: BrutalButtonVariant.surface,
                          compact: true,
                          onPressed: () => AppRouter.openSettings(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              BrutalSectionHeader(
                title: strings.memoryStatusSection,
                accentColor: tokens.accentBlue,
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 4),
                child: BrutalSurface(
                  shadowOffset: BrutalConstants.sMd,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          BrutalBadge(
                            label: strings.memoryFactsCountBadge(
                              snapshot.facts.length,
                            ),
                            fillColor: tokens.accentGreen,
                          ),
                          BrutalBadge(
                            label: strings.memorySummariesCountBadge(
                              snapshot.summaries.length,
                              AppConstants.memoryHierarchicalMergeThreshold,
                            ),
                            fillColor: tokens.accentYellow,
                          ),
                          if (hasFts5)
                            BrutalBadge(
                              label: 'SQLite FTS5',
                              fillColor: tokens.accentBlue,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        unprocessedCount >=
                                AppConstants.memoryExtractionInterval
                            ? strings.memoryReadyToSyncLabel(unprocessedCount)
                            : strings.memoryProgressLabel(
                                unprocessedCount,
                                AppConstants.memoryExtractionInterval,
                              ),
                        style: BrutalTypography.captionMeta(tokens.inkMuted),
                      ),
                      const SizedBox(height: 12),
                      BrutalButton(
                        key: const Key('memory_sync_now_button'),
                        label: _isSyncing
                            ? strings.syncingMemory
                            : strings.syncMemoryNow,
                        icon: Icons.auto_awesome_rounded,
                        variant: BrutalButtonVariant.primary,
                        isLoading: _isSyncing,
                        compact: true,
                        onPressed: _isSyncing ? null : _syncNow,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              BrutalSectionHeader(
                title: strings.coreMemorySection,
                accentColor: tokens.accentPink,
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 4),
                child: BrutalSurface(
                  key: const Key('memory_core_card'),
                  shadowOffset: BrutalConstants.sMd,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    snapshot.state.hasCoreMemory
                        ? snapshot.state.coreMemory
                        : strings.coreMemoryEmptyHint,
                    style: snapshot.state.hasCoreMemory
                        ? BrutalTypography.bodyDefault(tokens.inkPrimary)
                        : BrutalTypography.captionMeta(tokens.inkMuted),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              BrutalSectionHeader(
                title: strings.rollingSummariesSection,
                accentColor: tokens.accentYellow,
              ),
              const SizedBox(height: 10),
              if (snapshot.summaries.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 4),
                  child: BrutalSurface(
                    shadowOffset: BrutalConstants.sSm,
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      strings.rollingSummariesEmptyHint,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                  ),
                )
              else
                ...snapshot.summaries.map(
                  (summary) => Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 10),
                    child: BrutalSurface(
                      shadowOffset: BrutalConstants.sSm,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          BrutalBadge(
                            label: strings.memoryTurnsRange(
                              summary.startSequence,
                              summary.endSequence,
                            ),
                            fillColor: tokens.accentYellow,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            summary.summary,
                            style: BrutalTypography.bodyDefault(
                              tokens.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              BrutalSectionHeader(
                title: strings.factBookSection,
                accentColor: tokens.accentGreen,
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('memory_add_fact_field'),
                      controller: _factController,
                      enabled: !_isAddingFact,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addManualFact(),
                      decoration: InputDecoration(
                        hintText: strings.addFactHint,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  BrutalIconButton(
                    key: const Key('memory_add_fact_button'),
                    tooltip: strings.addFactTooltip,
                    fillColor: tokens.accentGreen,
                    iconColor: tokens.onAccentInk,
                    icon: Icons.add_rounded,
                    onPressed: _isAddingFact ? null : _addManualFact,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (snapshot.facts.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 4),
                  child: BrutalSurface(
                    shadowOffset: BrutalConstants.sSm,
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      strings.factBookEmptyHint,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                  ),
                )
              else
                ...snapshot.facts.map(
                  (fact) => _FactRowTile(
                    key: ValueKey<String>('memory_fact_${fact.id}'),
                    fact: fact,
                    deleteTooltip: strings.deleteFactTooltip,
                    onDelete: () => _deleteFact(fact.id),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FactRowTile extends StatelessWidget {
  const _FactRowTile({
    super.key,
    required this.fact,
    required this.deleteTooltip,
    required this.onDelete,
  });

  final MemoryFactModel fact;
  final String deleteTooltip;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 10),
      child: BrutalSurface(
        shadowOffset: BrutalConstants.sSm,
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        child: Row(
          children: <Widget>[
            Icon(Icons.bookmark_rounded, size: 18, color: tokens.inkPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                fact.content,
                style: BrutalTypography.bodyDefault(tokens.inkPrimary),
              ),
            ),
            IconButton(
              key: ValueKey<String>('delete_fact_${fact.id}'),
              tooltip: deleteTooltip,
              onPressed: onDelete,
              icon: Icon(
                Icons.close_rounded,
                size: 19,
                color: tokens.errorText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
