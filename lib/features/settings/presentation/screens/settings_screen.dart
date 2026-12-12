import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_language.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/brutal_theme.dart';
import '../../../../core/widgets/brutal_widgets.dart';
import '../../domain/app_theme_mode.dart';
import '../../domain/token_compression_mode.dart';
import '../providers/settings_provider.dart';

/// Configuration screen for app/chat language, AI token compression, and
/// universal OpenAI-compatible API connection (URL, encrypted API Key, Model).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _baseUrlController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _modelIdController = TextEditingController();
  final _memoryModelIdController = TextEditingController();

  bool _hasInitializedForm = false;
  bool _obscureApiKey = true;
  bool _isSaving = false;
  AppLanguage _selectedLanguage = AppLanguage.en;
  AppThemePreference _selectedTheme = AppThemePreference.system;
  TokenCompressionMode _selectedCompression = TokenCompressionMode.balanced;
  bool _longTermMemoryEnabled = AppConstants.defaultLongTermMemoryEnabled;

  @override
  void dispose() {
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelIdController.dispose();
    _memoryModelIdController.dispose();
    super.dispose();
  }

  String? _validateBaseUrl(String? value, AppStrings strings) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return strings.baseUrlRequiredError;
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      return strings.baseUrlInvalidError;
    }
    return null;
  }

  String? _validateModelId(String? value, AppStrings strings) {
    if (value == null || value.trim().isEmpty) {
      return strings.modelIdRequiredError;
    }
    return null;
  }

  Future<void> _changeLanguage(AppLanguage nextLanguage) async {
    if (_isSaving || nextLanguage == _selectedLanguage) {
      return;
    }

    HapticFeedback.selectionClick();
    final previous = _selectedLanguage;
    setState(() {
      _selectedLanguage = nextLanguage;
    });

    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveAppLanguage(nextLanguage.code);
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      final nextStrings = AppStrings.forLanguage(nextLanguage);
      showBrutalSnackBar(
        context,
        nextStrings.languageUpdatedSnackbar(nextLanguage.nativeName),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedLanguage = previous;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveSettings(error),
        isError: true,
      );
    }
  }

  String _themeLabel(AppThemePreference preference, AppStrings strings) {
    return switch (preference) {
      AppThemePreference.system => strings.themeSystemLabel,
      AppThemePreference.light => strings.themeLightLabel,
      AppThemePreference.dark => strings.themeDarkLabel,
    };
  }

  Future<void> _changeThemeMode(AppThemePreference nextTheme) async {
    if (_isSaving || nextTheme == _selectedTheme) {
      return;
    }

    HapticFeedback.selectionClick();
    final previous = _selectedTheme;
    setState(() {
      _selectedTheme = nextTheme;
    });

    try {
      await ref.read(settingsRepositoryProvider).saveThemeMode(nextTheme.code);
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.themeUpdatedSnackbar(_themeLabel(nextTheme, strings)),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedTheme = previous;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveSettings(error),
        isError: true,
      );
    }
  }

  String _compressionLabel(TokenCompressionMode mode, AppStrings strings) {
    return switch (mode) {
      TokenCompressionMode.off => strings.tokenCompressionOffLabel,
      TokenCompressionMode.balanced => strings.tokenCompressionBalancedLabel,
      TokenCompressionMode.aggressive =>
        strings.tokenCompressionAggressiveLabel,
    };
  }

  Future<void> _changeTokenCompression(TokenCompressionMode nextMode) async {
    if (_isSaving || nextMode == _selectedCompression) {
      return;
    }

    HapticFeedback.selectionClick();
    final previous = _selectedCompression;
    setState(() {
      _selectedCompression = nextMode;
    });

    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveTokenCompression(nextMode.code);
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.tokenCompressionUpdatedSnackbar(
          _compressionLabel(nextMode, strings),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedCompression = previous;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveSettings(error),
        isError: true,
      );
    }
  }

  Future<void> _changeLongTermMemoryEnabled(bool enabled) async {
    if (_isSaving || enabled == _longTermMemoryEnabled) {
      return;
    }

    HapticFeedback.selectionClick();
    final previous = _longTermMemoryEnabled;
    setState(() {
      _longTermMemoryEnabled = enabled;
    });

    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveLongTermMemoryEnabled(enabled);
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.longTermMemoryUpdatedSnackbar(enabled),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _longTermMemoryEnabled = previous;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(
        context,
        strings.failedToSaveSettings(error),
        isError: true,
      );
    }
  }

  Future<void> _saveSettings() async {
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
      final saved = await ref
          .read(settingsRepositoryProvider)
          .saveSettings(
            baseUrl: _baseUrlController.text,
            apiKey: _apiKeyController.text,
            modelId: _modelIdController.text,
            appLanguage: _selectedLanguage.code,
            tokenCompression: _selectedCompression.code,
            themeMode: _selectedTheme.code,
            longTermMemoryEnabled: _longTermMemoryEnabled,
            memoryModelId: _memoryModelIdController.text,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      _baseUrlController.text = saved.baseUrl;
      _apiKeyController.text = saved.apiKey;
      _modelIdController.text = saved.modelId;
      _memoryModelIdController.text = saved.memoryModelId;
      _selectedLanguage = AppLanguage.fromCode(saved.appLanguage);
      _selectedTheme = saved.themePreference;
      _selectedCompression = saved.compressionMode;
      _longTermMemoryEnabled = saved.longTermMemoryEnabled;
      setState(() {
        _isSaving = false;
      });
      final strings = AppStrings.forLanguage(_selectedLanguage);
      showBrutalSnackBar(context, strings.settingsSavedSnackbar);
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
        strings.failedToSaveSettings(error),
        isError: true,
      );
    }
  }

  void _resetToDefaults() {
    if (_isSaving) {
      return;
    }
    _baseUrlController.text = AppConstants.defaultBaseUrl;
    _modelIdController.text = AppConstants.defaultModelId;
    _memoryModelIdController.text = AppConstants.defaultMemoryModelId;
    final strings = ref.read(appStringsProvider);
    showBrutalSnackBar(context, strings.defaultsFilledSnackbar);
  }

  Future<void> _clearApiKey() async {
    if (_isSaving) {
      return;
    }
    setState(() {
      _isSaving = true;
    });

    try {
      await ref.read(settingsRepositoryProvider).clearApiKey();
      if (!mounted) {
        return;
      }
      ref.invalidate(routerSettingsProvider);
      _apiKeyController.clear();
      setState(() {
        _isSaving = false;
      });
      final strings = ref.read(appStringsProvider);
      showBrutalSnackBar(context, strings.apiKeyClearedSnackbar);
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
        strings.failedToClearApiKey(error),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(routerSettingsProvider);
    final strings = ref.watch(appStringsProvider);
    final tokens = context.brutal;

    if (!_hasInitializedForm) {
      if (settingsAsync.isLoading) {
        return Scaffold(
          appBar: AppBar(title: Text(strings.settingsTitle)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      if (settingsAsync.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text(strings.settingsTitle)),
          body: Center(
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
                                strings.unableToLoadSettings,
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
                        child: Center(
                          child: BrutalButton(
                            label: strings.retry,
                            icon: Icons.refresh_rounded,
                            variant: BrutalButtonVariant.secondary,
                            onPressed: () =>
                                ref.invalidate(routerSettingsProvider),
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
      final settings = settingsAsync.value;
      if (settings != null) {
        _hasInitializedForm = true;
        _baseUrlController.text = settings.baseUrl;
        _apiKeyController.text = settings.apiKey;
        _modelIdController.text = settings.modelId;
        _memoryModelIdController.text = settings.memoryModelId;
        _selectedLanguage = AppLanguage.fromCode(settings.appLanguage);
        _selectedTheme = settings.themePreference;
        _selectedCompression = settings.compressionMode;
        _longTermMemoryEnabled = settings.longTermMemoryEnabled;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(strings.settingsTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.translate_rounded,
                          size: 20,
                          color: tokens.inkPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.languageSectionTitle,
                            style: BrutalTypography.cardTitle(tokens.inkPrimary)
                                .copyWith(fontSize: 15.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.languageSectionSubtitle,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<AppLanguage>(
                        key: const Key('settings_language_selector'),
                        showSelectedIcon: false,
                        segments: const <ButtonSegment<AppLanguage>>[
                          ButtonSegment<AppLanguage>(
                            value: AppLanguage.en,
                            label: Text(
                              'English',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<AppLanguage>(
                            value: AppLanguage.id,
                            label: Text(
                              'Bahasa Indonesia',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: <AppLanguage>{_selectedLanguage},
                        onSelectionChanged: _isSaving
                            ? null
                            : (selection) {
                                if (selection.isNotEmpty) {
                                  _changeLanguage(selection.first);
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.contrast_rounded,
                          size: 20,
                          color: tokens.inkPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.themeSectionTitle,
                            style: BrutalTypography.cardTitle(tokens.inkPrimary)
                                .copyWith(fontSize: 15.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.themeSectionSubtitle,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<AppThemePreference>(
                        key: const Key('settings_theme_selector'),
                        showSelectedIcon: false,
                        segments: <ButtonSegment<AppThemePreference>>[
                          ButtonSegment<AppThemePreference>(
                            value: AppThemePreference.system,
                            label: Text(
                              strings.themeSystemLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<AppThemePreference>(
                            value: AppThemePreference.light,
                            label: Text(
                              strings.themeLightLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<AppThemePreference>(
                            value: AppThemePreference.dark,
                            label: Text(
                              strings.themeDarkLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: <AppThemePreference>{_selectedTheme},
                        onSelectionChanged: _isSaving
                            ? null
                            : (selection) {
                                if (selection.isNotEmpty) {
                                  _changeThemeMode(selection.first);
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.compress_rounded,
                          size: 20,
                          color: tokens.inkPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.tokenCompressionSectionTitle,
                            style: BrutalTypography.cardTitle(tokens.inkPrimary)
                                .copyWith(fontSize: 15.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.tokenCompressionSectionSubtitle,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<TokenCompressionMode>(
                        key: const Key('settings_token_compression_selector'),
                        showSelectedIcon: false,
                        segments: <ButtonSegment<TokenCompressionMode>>[
                          ButtonSegment<TokenCompressionMode>(
                            value: TokenCompressionMode.off,
                            label: Text(
                              strings.tokenCompressionOffLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<TokenCompressionMode>(
                            value: TokenCompressionMode.balanced,
                            label: Text(
                              strings.tokenCompressionBalancedLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<TokenCompressionMode>(
                            value: TokenCompressionMode.aggressive,
                            label: Text(
                              strings.tokenCompressionAggressiveLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: <TokenCompressionMode>{_selectedCompression},
                        onSelectionChanged: _isSaving
                            ? null
                            : (selection) {
                                if (selection.isNotEmpty) {
                                  _changeTokenCompression(selection.first);
                                }
                              },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.accentPink,
                        borderRadius: BorderRadius.circular(
                          BrutalConstants.rTag,
                        ),
                        border: Border.all(
                          color: tokens.inkBorder,
                          width: BrutalConstants.bMicro,
                        ),
                      ),
                      child: Text(
                        key: const Key('settings_token_compression_hint'),
                        strings.tokenCompressionModeHint(
                          _selectedCompression.code,
                        ),
                        style: BrutalTypography.captionMeta(tokens.onAccentInk)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.psychology_rounded,
                          size: 20,
                          color: tokens.inkPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.longTermMemorySectionTitle,
                            style: BrutalTypography.cardTitle(tokens.inkPrimary)
                                .copyWith(fontSize: 15.5),
                          ),
                        ),
                        Switch(
                          key: const Key('settings_long_term_memory_switch'),
                          value: _longTermMemoryEnabled,
                          onChanged: _isSaving
                              ? null
                              : _changeLongTermMemoryEnabled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.longTermMemorySectionSubtitle,
                      style: BrutalTypography.captionMeta(tokens.inkMuted),
                    ),
                    const SizedBox(height: 10),
                    BrutalBadge(
                      label: _longTermMemoryEnabled
                          ? strings.longTermMemoryStatusOn
                          : strings.longTermMemoryStatusOff,
                      fillColor: _longTermMemoryEnabled
                          ? tokens.accentGreen
                          : tokens.disabledBg,
                      textColor: _longTermMemoryEnabled
                          ? tokens.onAccentInk
                          : tokens.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 4),
              child: BrutalSurface(
                color: tokens.accentGreen,
                shadowOffset: BrutalConstants.sMd,
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.verified_user_rounded,
                      size: 22,
                      color: tokens.onAccentInk,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            strings.encryptedStorageTitle,
                            style:
                                BrutalTypography.cardTitle(tokens.onAccentInk)
                                    .copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.encryptedStorageBody,
                            style: BrutalTypography.captionMeta(
                              tokens.onAccentInk,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const Key('settings_base_url_field'),
              controller: _baseUrlController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              enabled: !_isSaving,
              style: BrutalTypography.monoField(tokens.inkPrimary),
              decoration: InputDecoration(
                labelText: strings.baseUrlLabel,
                hintText: AppConstants.defaultBaseUrl,
                helperText: strings.baseUrlHelper,
                prefixIcon: const Icon(Icons.link_rounded),
              ),
              validator: (value) => _validateBaseUrl(value, strings),
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('settings_api_key_field'),
              controller: _apiKeyController,
              obscureText: _obscureApiKey,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              enabled: !_isSaving,
              style: BrutalTypography.monoField(tokens.inkPrimary),
              decoration: InputDecoration(
                labelText: strings.apiKeyLabel,
                hintText: strings.apiKeyHint,
                prefixIcon: const Icon(Icons.key_rounded),
                suffixIcon: IconButton(
                  key: const Key('settings_toggle_api_key_visibility'),
                  tooltip: _obscureApiKey
                      ? strings.showApiKeyTooltip
                      : strings.hideApiKeyTooltip,
                  onPressed: () {
                    setState(() {
                      _obscureApiKey = !_obscureApiKey;
                    });
                  },
                  icon: Icon(
                    _obscureApiKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('settings_model_id_field'),
              controller: _modelIdController,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              enabled: !_isSaving,
              style: BrutalTypography.monoField(tokens.inkPrimary),
              decoration: InputDecoration(
                labelText: strings.modelIdLabel,
                hintText: AppConstants.defaultModelId,
                helperText: strings.modelIdHelper,
                prefixIcon: const Icon(Icons.hub_rounded),
              ),
              validator: (value) => _validateModelId(value, strings),
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const Key('settings_memory_model_id_field'),
              controller: _memoryModelIdController,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              enabled: !_isSaving,
              style: BrutalTypography.monoField(tokens.inkPrimary),
              decoration: InputDecoration(
                labelText: strings.memoryModelIdLabel,
                hintText: strings.memoryModelIdHint,
                helperText: strings.memoryModelIdHelper,
                helperMaxLines: 2,
                prefixIcon: const Icon(Icons.memory_rounded),
              ),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: <Widget>[
                BrutalButton(
                  key: const Key('settings_reset_defaults_button'),
                  label: strings.resetDefaults,
                  icon: Icons.restore_rounded,
                  variant: BrutalButtonVariant.surface,
                  onPressed: _isSaving ? null : _resetToDefaults,
                ),
                BrutalButton(
                  key: const Key('settings_clear_api_key_button'),
                  label: strings.clearApiKey,
                  icon: Icons.delete_sweep_rounded,
                  variant: BrutalButtonVariant.danger,
                  onPressed: _isSaving ? null : _clearApiKey,
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: BrutalBottomBar(
        child: BrutalButton(
          key: const Key('settings_save_button'),
          label: _isSaving ? strings.saving : strings.saveSettings,
          icon: Icons.save_rounded,
          variant: BrutalButtonVariant.primary,
          isLoading: _isSaving,
          expand: true,
          onPressed: _isSaving ? null : _saveSettings,
        ),
      ),
    );
  }
}
