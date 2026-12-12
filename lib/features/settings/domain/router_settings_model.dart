import '../../../core/constants/app_constants.dart';
import 'app_theme_mode.dart';
import 'token_compression_mode.dart';

/// Immutable domain model holding universal OpenAI-compatible API connection
/// settings, global app language, theme mode, and AI token compression
/// preferences.
///
/// [baseUrl], [modelId], [appLanguage], [tokenCompression], and [themeMode]
/// are stored in Drift (`AppSettings`), while [apiKey] is stored exclusively
/// in encrypted secure storage (`FlutterSecureStorage`).
class RouterSettingsModel {
  const RouterSettingsModel({
    this.baseUrl = AppConstants.defaultBaseUrl,
    this.apiKey = '',
    this.modelId = AppConstants.defaultModelId,
    this.appLanguage = AppConstants.defaultAppLanguage,
    this.tokenCompression = AppConstants.defaultTokenCompression,
    this.themeMode = AppConstants.defaultThemeMode,
    this.longTermMemoryEnabled = AppConstants.defaultLongTermMemoryEnabled,
    this.memoryModelId = AppConstants.defaultMemoryModelId,
    this.updatedAt,
  });

  final String baseUrl;
  final String apiKey;
  final String modelId;
  final String appLanguage;
  final String tokenCompression;
  final String themeMode;
  final bool longTermMemoryEnabled;
  final String memoryModelId;
  final DateTime? updatedAt;

  /// Resolved enum representation of [tokenCompression].
  TokenCompressionMode get compressionMode =>
      TokenCompressionMode.fromCode(tokenCompression);

  /// Resolved enum representation of [themeMode].
  AppThemePreference get themePreference =>
      AppThemePreference.fromCode(themeMode);

  /// Model used for background memory extraction and hierarchical summary
  /// compression. Uses [memoryModelId] when configured, otherwise falls back
  /// to the main [modelId].
  String get effectiveMemoryModelId {
    final dedicated = memoryModelId.trim();
    return dedicated.isNotEmpty ? dedicated : modelId.trim();
  }

  /// True when URL, API Key, and Model are all non-empty.
  bool get isConfigured =>
      baseUrl.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty &&
      modelId.trim().isNotEmpty;

  /// True when a non-empty API key is currently configured.
  bool get hasApiKey => apiKey.trim().isNotEmpty;

  RouterSettingsModel copyWith({
    String? baseUrl,
    String? apiKey,
    String? modelId,
    String? appLanguage,
    String? tokenCompression,
    String? themeMode,
    bool? longTermMemoryEnabled,
    String? memoryModelId,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return RouterSettingsModel(
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      modelId: modelId ?? this.modelId,
      appLanguage: appLanguage ?? this.appLanguage,
      tokenCompression: tokenCompression ?? this.tokenCompression,
      themeMode: themeMode ?? this.themeMode,
      longTermMemoryEnabled:
          longTermMemoryEnabled ?? this.longTermMemoryEnabled,
      memoryModelId: memoryModelId ?? this.memoryModelId,
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RouterSettingsModel &&
        other.baseUrl == baseUrl &&
        other.apiKey == apiKey &&
        other.modelId == modelId &&
        other.appLanguage == appLanguage &&
        other.tokenCompression == tokenCompression &&
        other.themeMode == themeMode &&
        other.longTermMemoryEnabled == longTermMemoryEnabled &&
        other.memoryModelId == memoryModelId &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    baseUrl,
    apiKey,
    modelId,
    appLanguage,
    tokenCompression,
    themeMode,
    longTermMemoryEnabled,
    memoryModelId,
    updatedAt,
  );

  @override
  String toString() =>
      'RouterSettingsModel(baseUrl: $baseUrl, apiKey: ${hasApiKey ? '[REDACTED]' : '<empty>'}, modelId: $modelId, memoryModelId: $memoryModelId, longTermMemoryEnabled: $longTermMemoryEnabled, appLanguage: $appLanguage, tokenCompression: $tokenCompression, themeMode: $themeMode, updatedAt: $updatedAt)';
}
