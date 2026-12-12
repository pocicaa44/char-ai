import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/character_json_file_service.dart';
import '../../domain/character_json_schema.dart';
import '../../domain/character_model.dart';

/// Neobrutalist modal dialog allowing the user to pick a single character
/// `.json` file, download a valid `character_template.json` to `Downloads`,
/// and validate + import the character into local storage.
class ImportCharacterJsonDialog extends ConsumerStatefulWidget {
  const ImportCharacterJsonDialog({super.key});

  @override
  ConsumerState<ImportCharacterJsonDialog> createState() =>
      _ImportCharacterJsonDialogState();
}

class _ImportCharacterJsonDialogState
    extends ConsumerState<ImportCharacterJsonDialog> {
  PickedJsonFile? _selectedFile;
  bool _isPickingFile = false;
  bool _isDownloadingTemplate = false;
  bool _isImporting = false;
  String? _errorMessage;
  String? _templateSavedMessage;

  bool get _isBusy => _isPickingFile || _isDownloadingTemplate || _isImporting;

  Future<void> _pickFile() async {
    if (_isBusy) {
      return;
    }

    setState(() {
      _isPickingFile = true;
      _errorMessage = null;
    });

    try {
      final picked = await ref
          .read(characterJsonFileServiceProvider)
          .pickJsonFile();
      if (!mounted) {
        return;
      }
      setState(() {
        if (picked != null) {
          _selectedFile = picked;
        }
        _isPickingFile = false;
      });
    } on CharacterFileTransferException catch (error) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isPickingFile = false;
        _errorMessage = _localizeFileError(strings, error);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isPickingFile = false;
        _errorMessage = strings.importReadFailedError;
      });
    }
  }

  Future<void> _downloadTemplate() async {
    if (_isBusy) {
      return;
    }

    setState(() {
      _isDownloadingTemplate = true;
      _errorMessage = null;
      _templateSavedMessage = null;
    });

    try {
      final appLanguage = ref.read(appLanguageProvider);
      final validator = ref.read(characterJsonValidatorProvider);
      final templateJson = validator.buildTemplateJson(language: appLanguage);
      final bytes = Uint8List.fromList(utf8.encode(templateJson));

      final result = await ref
          .read(characterJsonFileServiceProvider)
          .saveTemplateToDownloads(
            fileName: CharacterJsonValidator.templateFileName,
            bytes: bytes,
          );
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isDownloadingTemplate = false;
        _templateSavedMessage = strings.templateSavedNotice(result.location);
      });
    } on CharacterFileTransferException catch (error) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isDownloadingTemplate = false;
        _errorMessage = _localizeFileError(strings, error);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isDownloadingTemplate = false;
        _errorMessage = strings.importSaveTemplateFailedError;
      });
    }
  }

  Future<void> _confirmImport() async {
    final selected = _selectedFile;
    if (selected == null || _isBusy) {
      return;
    }

    setState(() {
      _isImporting = true;
      _errorMessage = null;
    });

    try {
      final validator = ref.read(characterJsonValidatorProvider);
      final payload = validator.decodeBytesAndParse(
        fileName: selected.fileName,
        bytes: selected.bytes,
      );

      final created = await ref
          .read(characterRepositoryProvider)
          .createCharacter(
            name: payload.name,
            language: payload.language,
            description: payload.description,
            personality: payload.personality,
            scenario: payload.scenario,
            speakingStyle: payload.speakingStyle,
            firstMessage: payload.firstMessage,
            exampleDialogue: payload.exampleDialogue,
          );

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop<CharacterModel>(created);
    } on CharacterJsonValidationException catch (error) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isImporting = false;
        _errorMessage = _localizeValidationError(strings, error);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      final strings = ref.read(appStringsProvider);
      setState(() {
        _isImporting = false;
        _errorMessage = strings.importUnexpectedError;
      });
    }
  }

  String _localizeValidationError(
    AppStrings strings,
    CharacterJsonValidationException error,
  ) {
    return switch (error.code) {
      CharacterJsonErrorCode.invalidFileExtension =>
        strings.importInvalidExtensionError,
      CharacterJsonErrorCode.emptyFile => strings.importEmptyFileError,
      CharacterJsonErrorCode.fileTooLarge => strings.importFileTooLargeError,
      CharacterJsonErrorCode.invalidUtf8 => strings.importInvalidUtf8Error,
      CharacterJsonErrorCode.invalidJsonSyntax =>
        strings.importInvalidSyntaxError,
      CharacterJsonErrorCode.rootNotObject => strings.importRootNotObjectError,
      CharacterJsonErrorCode.unsupportedKeys =>
        strings.importUnsupportedKeysError(error.unknownKeys),
      CharacterJsonErrorCode.missingRequiredField =>
        strings.importMissingRequiredFieldError(error.fieldName ?? 'name'),
      CharacterJsonErrorCode.emptyRequiredField => strings.importEmptyNameError,
      CharacterJsonErrorCode.invalidFieldType =>
        strings.importInvalidFieldTypeError(error.fieldName ?? 'field'),
      CharacterJsonErrorCode.invalidLanguageValue =>
        strings.importInvalidLanguageError(error.invalidValue ?? ''),
    };
  }

  String _localizeFileError(
    AppStrings strings,
    CharacterFileTransferException error,
  ) {
    return switch (error.code) {
      CharacterFileErrorCode.busy => strings.importBusyError,
      CharacterFileErrorCode.permissionDenied =>
        strings.importPermissionDeniedError,
      CharacterFileErrorCode.fileTooLarge => strings.importFileTooLargeError,
      CharacterFileErrorCode.pickerUnavailable =>
        strings.importPickerUnavailableError,
      CharacterFileErrorCode.readFailed => strings.importReadFailedError,
      CharacterFileErrorCode.saveFailed =>
        strings.importSaveTemplateFailedError,
      CharacterFileErrorCode.unsupportedPlatform =>
        strings.importUnsupportedPlatformError,
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;
    final hasFile = _selectedFile != null;
    final innerRadius = BorderRadius.circular(
      BrutalConstants.rBrutal - BrutalConstants.bHeavy,
    );

    return PopScope(
      canPop: !_isImporting,
      child: Dialog(
        key: const Key('import_json_dialog'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 6),
          child: BrutalSurface(
            borderWidth: BrutalConstants.bHeavy,
            shadowOffset: BrutalConstants.sLg,
            child: ClipRRect(
              borderRadius: innerRadius,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                    decoration: BoxDecoration(
                      color: tokens.accentBlue,
                      border: Border(
                        bottom: BorderSide(
                          color: tokens.inkBorder,
                          width: BrutalConstants.bStandard,
                        ),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.upload_file_rounded,
                          size: 22,
                          color: tokens.onAccentInk,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            strings.importCharacterTitle,
                            style: BrutalTypography.cardTitle(
                              tokens.onAccentInk,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          BrutalPressable(
                            key: const Key('import_json_file_picker_input'),
                            onTap: _isBusy ? null : _pickFile,
                            fillColor: tokens.bgSurface,
                            borderWidth: BrutalConstants.bStandard,
                            shadowOffset: BrutalConstants.sSm,
                            haptic: BrutalHaptic.selection,
                            minHeight: 54,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: hasFile
                                        ? tokens.accentYellow
                                        : tokens.bgSurfaceAlt,
                                    borderRadius: BorderRadius.circular(
                                      BrutalConstants.rTag,
                                    ),
                                    border: Border.all(
                                      color: tokens.inkBorder,
                                      width: BrutalConstants.bMicro,
                                    ),
                                  ),
                                  child: Icon(
                                    hasFile
                                        ? Icons.description_rounded
                                        : Icons.folder_open_rounded,
                                    size: 18,
                                    color: hasFile
                                        ? tokens.onAccentInk
                                        : tokens.inkPrimary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _selectedFile?.fileName ??
                                        strings.chooseJsonFile,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        BrutalTypography.bodyDefault(
                                          hasFile
                                              ? tokens.inkPrimary
                                              : tokens.inkMuted,
                                        ).copyWith(
                                          fontWeight: hasFile
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (_isPickingFile)
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: tokens.inkPrimary,
                                    ),
                                  )
                                else
                                  Icon(
                                    hasFile
                                        ? Icons.swap_horiz_rounded
                                        : Icons.attach_file_rounded,
                                    size: 20,
                                    color: tokens.inkPrimary,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          BrutalButton(
                            key: const Key(
                              'import_json_download_template_button',
                            ),
                            label: _isDownloadingTemplate
                                ? strings.downloadingTemplate
                                : strings.downloadTemplate,
                            icon: Icons.download_rounded,
                            variant: BrutalButtonVariant.surface,
                            haptic: BrutalHaptic.selection,
                            isLoading: _isDownloadingTemplate,
                            expand: true,
                            onPressed: _isBusy ? null : _downloadTemplate,
                          ),
                          if (_templateSavedMessage != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.only(
                                right: 2,
                                bottom: 2,
                              ),
                              child: BrutalSurface(
                                key: const Key(
                                  'import_json_template_saved_banner',
                                ),
                                color: tokens.accentGreen,
                                shadowOffset: BrutalConstants.sSm,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: tokens.onAccentInk,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _templateSavedMessage!,
                                        style: BrutalTypography.captionMeta(
                                          tokens.onAccentInk,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (_errorMessage != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.only(
                                right: 2,
                                bottom: 2,
                              ),
                              child: BrutalSurface(
                                key: const Key('import_json_error_banner'),
                                color: tokens.dangerRed,
                                shadowOffset: BrutalConstants.sSm,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: Icon(
                                        Icons.error_rounded,
                                        size: 18,
                                        color: tokens.onAccentInk,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: BrutalTypography.captionMeta(
                                          tokens.onAccentInk,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.end,
                            children: <Widget>[
                              BrutalButton(
                                key: const Key('import_json_cancel_button'),
                                label: strings.cancel,
                                variant: BrutalButtonVariant.surface,
                                haptic: BrutalHaptic.selection,
                                onPressed: _isImporting
                                    ? null
                                    : () => Navigator.of(context).pop(),
                              ),
                              BrutalButton(
                                key: const Key('import_json_confirm_button'),
                                label: _isImporting
                                    ? strings.importingAction
                                    : strings.importAction,
                                icon: Icons.check_rounded,
                                variant: BrutalButtonVariant.primary,
                                isLoading: _isImporting,
                                onPressed: (hasFile && !_isBusy)
                                    ? _confirmImport
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
