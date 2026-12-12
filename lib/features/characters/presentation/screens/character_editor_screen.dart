import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/character_avatar_service.dart';
import '../../domain/character_model.dart';
import '../widgets/character_avatar.dart';

/// Create or Edit form for a custom AI character persona, including compressed
/// local profile photo picking and per-character language selection.
class CharacterEditorScreen extends ConsumerStatefulWidget {
  const CharacterEditorScreen({super.key, this.character});

  /// Existing character when editing; `null` when creating a new character.
  final CharacterModel? character;

  bool get isEditing => character != null;

  @override
  ConsumerState<CharacterEditorScreen> createState() =>
      _CharacterEditorScreenState();
}

class _CharacterEditorScreenState extends ConsumerState<CharacterEditorScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _personalityController;
  late final TextEditingController _scenarioController;
  late final TextEditingController _speakingStyleController;
  late final TextEditingController _firstMessageController;
  late final TextEditingController _exampleDialogueController;
  late final CharacterAvatarService _avatarService;

  late CharacterLanguage _selectedLanguage;
  String? _avatarPath;
  final List<String> _newlyPickedAvatarPaths = <String>[];
  bool _savedSuccessfully = false;
  bool _isPickingImage = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _avatarService = ref.read(characterAvatarServiceProvider);
    final character = widget.character;
    _nameController = TextEditingController(text: character?.name ?? '');
    _descriptionController = TextEditingController(
      text: character?.description ?? '',
    );
    _personalityController = TextEditingController(
      text: character?.personality ?? '',
    );
    _scenarioController = TextEditingController(
      text: character?.scenario ?? '',
    );
    _speakingStyleController = TextEditingController(
      text: character?.speakingStyle ?? '',
    );
    _firstMessageController = TextEditingController(
      text: character?.firstMessage ?? '',
    );
    _exampleDialogueController = TextEditingController(
      text: character?.exampleDialogue ?? '',
    );
    _selectedLanguage = CharacterLanguage.fromCode(character?.language);
    _avatarPath = character?.avatarPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _personalityController.dispose();
    _scenarioController.dispose();
    _speakingStyleController.dispose();
    _firstMessageController.dispose();
    _exampleDialogueController.dispose();

    // Clean up any temporary newly picked avatar files not kept by a save.
    for (final path in _newlyPickedAvatarPaths) {
      if (!_savedSuccessfully || path != _avatarPath) {
        unawaited(_avatarService.deleteManagedAvatar(path));
      }
    }
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source) async {
    if (_isPickingImage || _isSaving) {
      return;
    }

    setState(() {
      _isPickingImage = true;
    });

    try {
      final optimizedPath = await _avatarService.pickAndOptimizeAvatar(
        source: source,
      );
      if (!mounted) {
        if (optimizedPath != null) {
          unawaited(_avatarService.deleteManagedAvatar(optimizedPath));
        }
        return;
      }

      if (optimizedPath != null) {
        _newlyPickedAvatarPaths.add(optimizedPath);
        setState(() {
          _avatarPath = optimizedPath;
        });
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToPickPhoto(error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImage = false;
        });
      }
    }
  }

  void _removeAvatar() {
    if (_isSaving || _isPickingImage) {
      return;
    }
    setState(() {
      _avatarPath = null;
    });
  }

  Future<void> _showAvatarOptionsSheet() async {
    if (_isSaving || _isPickingImage) {
      return;
    }

    final strings = ref.read(appStringsProvider);
    final hasPhoto = _avatarPath != null && _avatarPath!.trim().isNotEmpty;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (sheetContext) {
        final tokens = sheetContext.brutal;
        return Container(
          decoration: BoxDecoration(
            color: tokens.bgSurface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(BrutalConstants.rSheetTop),
            ),
            border: Border(
              top: BorderSide(
                color: tokens.inkBorder,
                width: BrutalConstants.bHeavy,
              ),
              left: BorderSide(
                color: tokens.inkBorder,
                width: BrutalConstants.bHeavy,
              ),
              right: BorderSide(
                color: tokens.inkBorder,
                width: BrutalConstants.bHeavy,
              ),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: tokens.inkBorder,
                      borderRadius: BorderRadius.circular(
                        BrutalConstants.rPill,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: BrutalConstants.bMicro,
                    thickness: BrutalConstants.bMicro,
                    color: tokens.inkBorder,
                  ),
                  ListTile(
                    key: const Key('avatar_option_gallery'),
                    leading: Icon(
                      Icons.photo_library_rounded,
                      color: tokens.inkPrimary,
                    ),
                    title: Text(
                      strings.chooseFromGallery,
                      style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop('gallery'),
                  ),
                  Divider(
                    height: BrutalConstants.bMicro,
                    thickness: BrutalConstants.bMicro,
                    color: tokens.inkBorder,
                  ),
                  ListTile(
                    key: const Key('avatar_option_camera'),
                    leading: Icon(
                      Icons.photo_camera_rounded,
                      color: tokens.inkPrimary,
                    ),
                    title: Text(
                      strings.takePhoto,
                      style: BrutalTypography.bodyDefault(tokens.inkPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop('camera'),
                  ),
                  if (hasPhoto) ...<Widget>[
                    Divider(
                      height: BrutalConstants.bMicro,
                      thickness: BrutalConstants.bMicro,
                      color: tokens.inkBorder,
                    ),
                    ListTile(
                      key: const Key('avatar_option_remove'),
                      leading: Icon(
                        Icons.delete_rounded,
                        color: tokens.errorText,
                      ),
                      title: Text(
                        strings.characterPhotoRemove,
                        style: BrutalTypography.bodyDefault(tokens.errorText)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      onTap: () => Navigator.of(sheetContext).pop('remove'),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    switch (action) {
      case 'gallery':
        await _pickAvatar(ImageSource.gallery);
      case 'camera':
        await _pickAvatar(ImageSource.camera);
      case 'remove':
        _removeAvatar();
    }
  }

  Future<void> _saveCharacter() async {
    if (_isSaving) {
      return;
    }
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final repository = ref.read(characterRepositoryProvider);
      final existing = widget.character;

      if (existing == null) {
        await repository.createCharacter(
          name: _nameController.text,
          avatarPath: _avatarPath,
          description: _descriptionController.text,
          personality: _personalityController.text,
          scenario: _scenarioController.text,
          speakingStyle: _speakingStyleController.text,
          firstMessage: _firstMessageController.text,
          exampleDialogue: _exampleDialogueController.text,
          language: _selectedLanguage.code,
        );
      } else {
        await repository.updateCharacter(
          existing.copyWith(
            name: _nameController.text,
            avatarPath: _avatarPath,
            clearAvatarPath: _avatarPath == null,
            description: _descriptionController.text,
            personality: _personalityController.text,
            scenario: _scenarioController.text,
            speakingStyle: _speakingStyleController.text,
            firstMessage: _firstMessageController.text,
            exampleDialogue: _exampleDialogueController.text,
            language: _selectedLanguage.code,
          ),
        );
      }

      _savedSuccessfully = true;

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveCharacter(error),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;
    final hasPhoto = _avatarPath != null && _avatarPath!.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? strings.editCharacter : strings.createCharacter,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: <Widget>[
            Center(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _nameController,
                builder: (context, value, _) {
                  final previewName = value.text.trim().isEmpty
                      ? strings.newCharacter
                      : value.text.trim();
                  return Column(
                    children: <Widget>[
                      GestureDetector(
                        key: const Key('character_avatar_picker_tap'),
                        onTap: (_isSaving || _isPickingImage)
                            ? null
                            : _showAvatarOptionsSheet,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            CharacterAvatar(
                              name: previewName,
                              avatarPath: _avatarPath,
                              radius: 42,
                              shadowOffset: BrutalConstants.sMd,
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: tokens.accentPink,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: tokens.inkBorder,
                                    width: BrutalConstants.bStandard,
                                  ),
                                ),
                                child: _isPickingImage
                                    ? Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: tokens.onAccentInk,
                                        ),
                                      )
                                    : Icon(
                                        Icons.camera_alt_rounded,
                                        size: 16,
                                        color: tokens.onAccentInk,
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        previewName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BrutalTypography.cardTitle(tokens.inkPrimary)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          BrutalButton(
                            key: const Key('character_pick_photo_button'),
                            label: hasPhoto
                                ? strings.characterPhotoChange
                                : strings.characterPhotoChoose,
                            icon: Icons.add_photo_alternate_rounded,
                            variant: BrutalButtonVariant.secondary,
                            haptic: BrutalHaptic.selection,
                            onPressed: (_isSaving || _isPickingImage)
                                ? null
                                : _showAvatarOptionsSheet,
                          ),
                          if (hasPhoto)
                            BrutalButton(
                              key: const Key('character_remove_photo_button'),
                              label: strings.characterPhotoRemove,
                              icon: Icons.close_rounded,
                              variant: BrutalButtonVariant.danger,
                              onPressed: (_isSaving || _isPickingImage)
                                  ? null
                                  : _removeAvatar,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.photoOptimizedHint,
                        textAlign: TextAlign.center,
                        style: BrutalTypography.captionMeta(tokens.inkMuted),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
            BrutalSectionHeader(
              title: strings.identitySection,
              accentColor: tokens.accentPink,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('character_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.nameLabel,
                hintText: strings.nameHint,
                prefixIcon: const Icon(Icons.badge_rounded),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return strings.nameRequiredError;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<CharacterLanguage>(
              key: const Key('character_language_field'),
              initialValue: _selectedLanguage,
              dropdownColor: tokens.bgSurface,
              decoration: InputDecoration(
                labelText: strings.characterLanguageLabel,
                helperText: strings.characterLanguageHelper,
                prefixIcon: const Icon(Icons.translate_rounded),
              ),
              items: CharacterLanguage.values
                  .map(
                    (lang) => DropdownMenuItem<CharacterLanguage>(
                      value: lang,
                      child: Text(strings.characterLanguageLabelFor(lang)),
                    ),
                  )
                  .toList(growable: false),
              onChanged: _isSaving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _selectedLanguage = value;
                        });
                      }
                    },
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('character_description_field'),
              controller: _descriptionController,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.descriptionLabel,
                hintText: strings.descriptionHint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            BrutalSectionHeader(
              title: strings.personaSection,
              accentColor: tokens.accentBlue,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('character_personality_field'),
              controller: _personalityController,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.personalityLabel,
                hintText: strings.personalityHint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('character_scenario_field'),
              controller: _scenarioController,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.scenarioLabel,
                hintText: strings.scenarioHint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('character_speaking_style_field'),
              controller: _speakingStyleController,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.speakingStyleLabel,
                hintText: strings.speakingStyleHint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            BrutalSectionHeader(
              title: strings.openingSection,
              accentColor: tokens.accentYellow,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('character_first_message_field'),
              controller: _firstMessageController,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              enabled: !_isSaving,
              decoration: InputDecoration(
                labelText: strings.firstMessageLabel,
                hintText: strings.firstMessageHint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('character_example_dialogue_field'),
              controller: _exampleDialogueController,
              minLines: 4,
              maxLines: 8,
              enabled: !_isSaving,
              style: BrutalTypography.monoField(tokens.inkPrimary),
              decoration: InputDecoration(
                labelText: strings.exampleDialogueLabel,
                hintText: strings.exampleDialogueHint,
                helperText: strings.exampleDialogueHelper,
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BrutalBottomBar(
        child: BrutalButton(
          key: const Key('character_save_button'),
          label: _isSaving
              ? strings.saving
              : (widget.isEditing
                    ? strings.saveChanges
                    : strings.createCharacter),
          icon: Icons.save_rounded,
          variant: BrutalButtonVariant.primary,
          isLoading: _isSaving,
          expand: true,
          onPressed: _isSaving ? null : _saveCharacter,
        ),
      ),
    );
  }
}
