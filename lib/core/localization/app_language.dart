import '../constants/app_constants.dart';

/// Supported UI and default chat languages configurable in Settings.
enum AppLanguage {
  en('en', 'English'),
  id('id', 'Bahasa Indonesia');

  const AppLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  static AppLanguage fromCode(String? code) {
    final normalized = code?.trim().toLowerCase();
    return switch (normalized) {
      'id' => AppLanguage.id,
      _ => AppLanguage.en,
    };
  }
}

/// Supported per-character conversation language preferences (English and
/// Bahasa Indonesia only, plus `auto` to follow App Language).
enum CharacterLanguage {
  auto('auto'),
  id('id'),
  en('en');

  const CharacterLanguage(this.code);

  final String code;

  static CharacterLanguage fromCode(String? code) {
    final normalized = code?.trim().toLowerCase();
    return switch (normalized) {
      'id' => CharacterLanguage.id,
      'en' => CharacterLanguage.en,
      _ => CharacterLanguage.auto,
    };
  }

  /// Resolves the effective language code used for chat prompts, falling back
  /// to [appLanguage] when set to [CharacterLanguage.auto].
  String resolveEffectiveCode(AppLanguage appLanguage) {
    if (this == CharacterLanguage.auto) {
      return appLanguage.code;
    }
    return code;
  }

  /// Human-readable language instruction name used inside the LLM System Prompt.
  static String promptDisplayNameForCode(String code) {
    return switch (code.trim().toLowerCase()) {
      'id' => 'Bahasa Indonesia',
      _ => 'English',
    };
  }

  /// Normalizes any persisted or user-supplied language code safely.
  static String normalizeCode(String? code) {
    if (code == null || code.trim().isEmpty) {
      return AppConstants.defaultCharacterLanguage;
    }
    return CharacterLanguage.fromCode(code).code;
  }
}
