import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../domain/character_model.dart';
import 'character_avatar.dart';

enum _CharacterCardAction { edit, delete }

/// Neobrutalist card displaying a custom AI character with press-down tactile
/// feedback and quick access to chat, edit, and delete actions.
class CharacterCard extends ConsumerWidget {
  const CharacterCard({
    super.key,
    required this.character,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final CharacterModel character;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _previewText(AppStrings strings) {
    for (final candidate in <String>[
      character.description,
      character.personality,
      character.scenario,
      character.firstMessage,
    ]) {
      final trimmed = candidate.trim();
      if (trimmed.isNotEmpty) {
        return trimmed.replaceAll(RegExp(r'\s+'), ' ');
      }
    }
    return strings.tapToStartConversation;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;
    final preview = _previewText(strings);
    final hasMetadata =
        character.description.trim().isNotEmpty ||
        character.personality.trim().isNotEmpty ||
        character.scenario.trim().isNotEmpty ||
        character.firstMessage.trim().isNotEmpty;
    final charLang = CharacterLanguage.fromCode(character.language);
    final langBadge = strings.characterLanguageShortBadge(charLang);

    return RepaintBoundary(
      child: BrutalPressable(
        key: ValueKey<String>('character_card_${character.id}'),
        onTap: onTap,
        fillColor: tokens.bgSurface,
        shadowOffset: BrutalConstants.sMd,
        haptic: BrutalHaptic.selection,
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        child: Row(
          children: <Widget>[
            CharacterAvatar(
              name: character.name,
              avatarPath: character.avatarPath,
              radius: 26,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          character.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BrutalTypography.cardTitle(tokens.inkPrimary),
                        ),
                      ),
                      if (langBadge.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 8),
                        BrutalBadge(
                          label: langBadge,
                          fillColor: tokens.accentBlue,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BrutalTypography.bodyDefault(tokens.inkMuted)
                        .copyWith(
                          fontStyle: hasMetadata
                              ? FontStyle.normal
                              : FontStyle.italic,
                        ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<_CharacterCardAction>(
              key: ValueKey<String>('character_menu_${character.id}'),
              tooltip: strings.characterOptionsTooltip,
              icon: Icon(Icons.more_vert_rounded, color: tokens.inkPrimary),
              onSelected: (action) {
                switch (action) {
                  case _CharacterCardAction.edit:
                    onEdit();
                  case _CharacterCardAction.delete:
                    onDelete();
                }
              },
              itemBuilder: (context) => <PopupMenuEntry<_CharacterCardAction>>[
                PopupMenuItem<_CharacterCardAction>(
                  value: _CharacterCardAction.edit,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.edit_rounded,
                        size: 20,
                        color: tokens.inkPrimary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        strings.edit,
                        style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem<_CharacterCardAction>(
                  value: _CharacterCardAction.delete,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.delete_rounded,
                        size: 20,
                        color: tokens.errorText,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        strings.delete,
                        style: BrutalTypography.bodyDefault(tokens.errorText)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
