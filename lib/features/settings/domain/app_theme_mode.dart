import 'package:material_ui/material_ui.dart';

/// User-selectable application theme preference persisted in local settings.
enum AppThemePreference {
  /// Follows the Android device system appearance.
  system('system'),

  /// Warm Paper Neobrutalist light theme.
  light('light'),

  /// Graphite Ink Neobrutalist dark theme with pure `#000000` borders.
  dark('dark');

  const AppThemePreference(this.code);

  /// Stable persisted identifier stored in Drift `AppSettings.themeMode`.
  final String code;

  /// Corresponding Flutter [ThemeMode] applied to [MaterialApp].
  ThemeMode get themeMode => switch (this) {
    AppThemePreference.system => ThemeMode.system,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.dark => ThemeMode.dark,
  };

  /// Parses a persisted string code into an [AppThemePreference], defaulting
  /// to [AppThemePreference.system].
  static AppThemePreference fromCode(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      'light' => AppThemePreference.light,
      'dark' => AppThemePreference.dark,
      'system' => AppThemePreference.system,
      _ => AppThemePreference.system,
    };
  }
}
