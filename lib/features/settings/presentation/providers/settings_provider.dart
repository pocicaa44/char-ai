import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/providers/core_providers.dart';
import '../../domain/app_theme_mode.dart';
import '../../domain/router_settings_model.dart';

/// Reactive stream of the local API, language, theme, and token compression
/// settings (Drift + SecureStorage).
final routerSettingsProvider = StreamProvider<RouterSettingsModel>((ref) {
  return ref.watch(settingsRepositoryProvider).watchSettings();
});

/// Currently active application & fallback chat language (`en` or `id`).
final appLanguageProvider = Provider<AppLanguage>((ref) {
  final settings = ref.watch(routerSettingsProvider).value;
  return AppLanguage.fromCode(settings?.appLanguage);
});

/// Currently active application [ThemeMode] (`system`, `light`, or `dark`).
final appThemeModeProvider = Provider<ThemeMode>((ref) {
  final settings = ref.watch(routerSettingsProvider).value;
  return AppThemePreference.fromCode(settings?.themeMode).themeMode;
});

/// Reactive localized UI copy bundle for the active [AppLanguage].
final appStringsProvider = Provider<AppStrings>((ref) {
  return AppStrings.forLanguage(ref.watch(appLanguageProvider));
});
