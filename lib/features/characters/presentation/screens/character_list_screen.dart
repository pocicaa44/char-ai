import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../domain/character_model.dart';
import '../providers/character_providers.dart';
import '../widgets/character_card.dart';
import '../widgets/import_character_json_dialog.dart';

/// Home screen launching directly into the local character list with zero auth.
class CharacterListScreen extends ConsumerWidget {
  const CharacterListScreen({super.key});

  Future<void> _openImportJsonDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final imported = await showDialog<CharacterModel>(
      context: context,
      builder: (_) => const ImportCharacterJsonDialog(),
    );
    if (imported == null || !context.mounted) {
      return;
    }
    final strings = ref.read(appStringsProvider);
    showBrutalSnackBar(
      context,
      strings.characterImportedSnackbar(imported.name),
    );
  }

  Future<void> _confirmAndDeleteCharacter(
    BuildContext context,
    WidgetRef ref,
    CharacterModel character,
  ) async {
    final strings = ref.read(appStringsProvider);
    final tokens = context.brutal;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return BrutalDialog(
          title: strings.deleteCharacterTitle,
          content: strings.deleteCharacterConfirm(character.name),
          accentHeaderColor: tokens.dangerRed,
          actions: <Widget>[
            BrutalButton(
              label: strings.cancel,
              variant: BrutalButtonVariant.surface,
              haptic: BrutalHaptic.selection,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            BrutalButton(
              key: const Key('confirm_delete_character_button'),
              label: strings.delete,
              variant: BrutalButtonVariant.danger,
              haptic: BrutalHaptic.medium,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(characterRepositoryProvider).deleteCharacter(character.id);
      if (!context.mounted) {
        return;
      }
      showBrutalSnackBar(
        context,
        strings.characterDeletedSnackbar(character.name),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      showBrutalSnackBar(
        context,
        strings.failedToDeleteCharacter(error),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final charactersAsync = ref.watch(charactersStreamProvider);
    final settingsAsync = ref.watch(routerSettingsProvider);
    final strings = ref.watch(appStringsProvider);
    final settings = settingsAsync.value;
    final showSetupBanner = settings != null && !settings.isConfigured;
    final tokens = context.brutal;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appTitle),
        actions: <Widget>[
          BrutalIconButton(
            key: const Key('nav_profile_button'),
            tooltip: strings.userPersonaTooltip,
            onPressed: () => AppRouter.openProfile(context),
            icon: Icons.person_rounded,
          ),
          const SizedBox(width: 4),
          BrutalIconButton(
            key: const Key('nav_settings_button'),
            tooltip: strings.routerSettingsTooltip,
            onPressed: () => AppRouter.openSettings(context),
            icon: Icons.settings_rounded,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (showSetupBanner)
            _ApiSetupBanner(
              strings: strings,
              onOpenSettings: () => AppRouter.openSettings(context),
            ),
          Expanded(
            child: charactersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: BrutalSurface(
                    shadowOffset: BrutalConstants.sLg,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        BrutalConstants.rBrutal - BrutalConstants.bStandard,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Container(
                            color: tokens.dangerRed,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.error_rounded,
                                  size: 22,
                                  color: tokens.onAccentInk,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    strings.couldNotLoadCharacters,
                                    style: BrutalTypography.cardTitle(
                                      tokens.onAccentInk,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: <Widget>[
                                Text(
                                  '$error',
                                  textAlign: TextAlign.center,
                                  style: BrutalTypography.captionMeta(
                                    tokens.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                BrutalButton(
                                  label: strings.retry,
                                  icon: Icons.refresh_rounded,
                                  variant: BrutalButtonVariant.secondary,
                                  onPressed: () =>
                                      ref.invalidate(charactersStreamProvider),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              data: (characters) {
                if (characters.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(28, 28, 28, 156),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: tokens.accentPink,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tokens.inkBorder,
                                width: BrutalConstants.bHeavy,
                              ),
                              boxShadow: tokens.hardShadow(BrutalConstants.sLg),
                            ),
                            child: Icon(
                              Icons.forum_rounded,
                              size: 42,
                              color: tokens.onAccentInk,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            strings.noCharactersTitle,
                            textAlign: TextAlign.center,
                            style: BrutalTypography.displayTitle(
                              tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            strings.noCharactersSubtitle,
                            textAlign: TextAlign.center,
                            style: BrutalTypography.bodyDefault(
                              tokens.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 24),
                          BrutalButton(
                            key: const Key('empty_create_character_button'),
                            label: strings.createCharacter,
                            icon: Icons.add_rounded,
                            variant: BrutalButtonVariant.primary,
                            onPressed: () =>
                                AppRouter.openCharacterCreate(context),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 156),
                  itemCount: characters.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final character = characters[index];
                    return CharacterCard(
                      character: character,
                      onTap: () => AppRouter.openChat(context, character.id),
                      onEdit: () =>
                          AppRouter.openCharacterEdit(context, character),
                      onDelete: () =>
                          _confirmAndDeleteCharacter(context, ref, character),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          BrutalFab(
            key: const Key('import_character_json_button'),
            onPressed: () => _openImportJsonDialog(context, ref),
            icon: Icons.upload_file_rounded,
            label: strings.importJson,
            fillColor: tokens.accentBlue,
            shadowOffset: BrutalConstants.sMd,
            borderWidth: BrutalConstants.bStandard,
            minHeight: 48,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          ),
          const SizedBox(height: 8),
          BrutalFab(
            key: const Key('create_character_fab'),
            onPressed: () => AppRouter.openCharacterCreate(context),
            icon: Icons.add_rounded,
            label: strings.newCharacter,
          ),
        ],
      ),
    );
  }
}

class _ApiSetupBanner extends StatelessWidget {
  const _ApiSetupBanner({required this.strings, required this.onOpenSettings});

  final AppStrings strings;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Padding(
        padding: const EdgeInsets.only(right: 4, bottom: 4),
        child: BrutalSurface(
          key: const Key('api_setup_banner'),
          color: tokens.accentCoral,
          shadowOffset: BrutalConstants.sMd,
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: <Widget>[
              Icon(Icons.key_rounded, size: 22, color: tokens.onAccentInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.setupBannerMessage,
                  style: BrutalTypography.captionMeta(tokens.onAccentInk)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              BrutalButton(
                key: const Key('setup_banner_settings_button'),
                label: strings.settings,
                variant: BrutalButtonVariant.surface,
                compact: true,
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
