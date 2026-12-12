import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/app_language.dart';
import '../domain/app_theme_mode.dart';
import '../domain/router_settings_model.dart';
import '../domain/token_compression_mode.dart';
import 'secure_storage_service.dart';

/// Persists non-secret settings (`baseUrl`, `modelId`, `appLanguage`,
/// `tokenCompression`, `themeMode`) in Drift `AppSettings` and stores the
/// secret `apiKey` exclusively in [SecureStorageService].
class SettingsRepository {
  SettingsRepository(this._db, this._secureStorage);

  final AppDatabase _db;
  final SecureStorageService _secureStorage;

  /// Loads current API, language, theme, and token compression settings,
  /// falling back to [AppConstants] defaults when no local record exists yet.
  Future<RouterSettingsModel> getSettings() async {
    final results = await Future.wait<Object?>(<Future<Object?>>[
      (_db.select(_db.appSettings)
            ..where((t) => t.id.equals(AppDatabase.singletonRowId)))
          .getSingleOrNull(),
      _secureStorage.readApiKey(),
    ]);
    return _mapRow(results[0] as AppSetting?, results[1] as String?);
  }

  /// Watches API, language, theme, and token compression settings reactively.
  Stream<RouterSettingsModel> watchSettings() {
    return (_db.select(_db.appSettings)
          ..where((t) => t.id.equals(AppDatabase.singletonRowId)))
        .watchSingleOrNull()
        .asyncMap((row) async {
          final apiKey = await _secureStorage.readApiKey();
          return _mapRow(row, apiKey);
        });
  }

  /// Saves [baseUrl], [modelId], optional [appLanguage], optional
  /// [tokenCompression], optional [themeMode], optional
  /// [longTermMemoryEnabled], and optional [memoryModelId] in SQLite and
  /// persists [apiKey] exclusively in encrypted secure storage.
  Future<RouterSettingsModel> saveSettings({
    required String baseUrl,
    required String apiKey,
    required String modelId,
    String? appLanguage,
    String? tokenCompression,
    String? themeMode,
    bool? longTermMemoryEnabled,
    String? memoryModelId,
  }) async {
    final normalizedBaseUrl = baseUrl.trim();
    final normalizedModelId = modelId.trim();
    final normalizedApiKey = apiKey.trim();
    final now = DateTime.now();

    final existing = await (_db.select(
      _db.appSettings,
    )..where((t) => t.id.equals(AppDatabase.singletonRowId))).getSingleOrNull();

    final resolvedBaseUrl = normalizedBaseUrl.isEmpty
        ? (existing?.baseUrl ?? AppConstants.defaultBaseUrl)
        : normalizedBaseUrl;
    final resolvedModelId = normalizedModelId.isEmpty
        ? (existing?.modelId ?? AppConstants.defaultModelId)
        : normalizedModelId;
    final resolvedLanguage = appLanguage == null
        ? AppLanguage.fromCode(existing?.appLanguage).code
        : AppLanguage.fromCode(appLanguage).code;
    final resolvedCompression = tokenCompression == null
        ? TokenCompressionMode.fromCode(existing?.tokenCompression).code
        : TokenCompressionMode.fromCode(tokenCompression).code;
    final resolvedThemeMode = themeMode == null
        ? AppThemePreference.fromCode(existing?.themeMode).code
        : AppThemePreference.fromCode(themeMode).code;
    final resolvedMemoryEnabled =
        longTermMemoryEnabled ??
        existing?.longTermMemoryEnabled ??
        AppConstants.defaultLongTermMemoryEnabled;
    final resolvedMemoryModelId = memoryModelId == null
        ? (existing?.memoryModelId ?? AppConstants.defaultMemoryModelId)
        : memoryModelId.trim();

    if (normalizedApiKey.isEmpty) {
      await _secureStorage.deleteApiKey();
    } else {
      await _secureStorage.writeApiKey(normalizedApiKey);
    }

    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion(
            id: const Value(AppDatabase.singletonRowId),
            baseUrl: Value(resolvedBaseUrl),
            modelId: Value(resolvedModelId),
            appLanguage: Value(resolvedLanguage),
            tokenCompression: Value(resolvedCompression),
            themeMode: Value(resolvedThemeMode),
            longTermMemoryEnabled: Value(resolvedMemoryEnabled),
            memoryModelId: Value(resolvedMemoryModelId),
            updatedAt: Value(now),
          ),
        );

    return RouterSettingsModel(
      baseUrl: resolvedBaseUrl,
      apiKey: normalizedApiKey,
      modelId: resolvedModelId,
      appLanguage: resolvedLanguage,
      tokenCompression: resolvedCompression,
      themeMode: resolvedThemeMode,
      longTermMemoryEnabled: resolvedMemoryEnabled,
      memoryModelId: resolvedMemoryModelId,
      updatedAt: now,
    );
  }

  /// Updates only the preferred app/chat language (`en` or `id`) immediately
  /// without disturbing stored API connection fields or API key.
  Future<RouterSettingsModel> saveAppLanguage(String appLanguage) async {
    final resolvedLanguage = AppLanguage.fromCode(appLanguage).code;
    return _updateNonSecretFields(appLanguage: resolvedLanguage);
  }

  /// Updates only the AI token compression mode (`off`, `balanced`, or
  /// `aggressive`) immediately without disturbing stored API credentials.
  Future<RouterSettingsModel> saveTokenCompression(
    String tokenCompression,
  ) async {
    final resolvedCompression = TokenCompressionMode.fromCode(tokenCompression)
        .code;
    return _updateNonSecretFields(tokenCompression: resolvedCompression);
  }

  /// Updates only the app theme mode (`system`, `light`, or `dark`)
  /// immediately without disturbing stored API credentials.
  Future<RouterSettingsModel> saveThemeMode(String themeMode) async {
    final resolvedThemeMode = AppThemePreference.fromCode(themeMode).code;
    return _updateNonSecretFields(themeMode: resolvedThemeMode);
  }

  /// Updates only whether Hybrid Long-Term Memory is enabled immediately
  /// without disturbing stored API credentials.
  Future<RouterSettingsModel> saveLongTermMemoryEnabled(bool enabled) async {
    return _updateNonSecretFields(longTermMemoryEnabled: enabled);
  }

  Future<RouterSettingsModel> _updateNonSecretFields({
    String? appLanguage,
    String? tokenCompression,
    String? themeMode,
    bool? longTermMemoryEnabled,
    String? memoryModelId,
  }) async {
    final existing = await (_db.select(
      _db.appSettings,
    )..where((t) => t.id.equals(AppDatabase.singletonRowId))).getSingleOrNull();
    final apiKey = await _secureStorage.readApiKey() ?? '';
    final now = DateTime.now();

    final resolvedBaseUrl = existing?.baseUrl ?? AppConstants.defaultBaseUrl;
    final resolvedModelId = existing?.modelId ?? AppConstants.defaultModelId;
    final resolvedLanguage =
        appLanguage ?? AppLanguage.fromCode(existing?.appLanguage).code;
    final resolvedCompression =
        tokenCompression ??
        TokenCompressionMode.fromCode(existing?.tokenCompression).code;
    final resolvedThemeMode =
        themeMode ?? AppThemePreference.fromCode(existing?.themeMode).code;
    final resolvedMemoryEnabled =
        longTermMemoryEnabled ??
        existing?.longTermMemoryEnabled ??
        AppConstants.defaultLongTermMemoryEnabled;
    final resolvedMemoryModelId =
        memoryModelId?.trim() ??
        existing?.memoryModelId ??
        AppConstants.defaultMemoryModelId;

    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion(
            id: const Value(AppDatabase.singletonRowId),
            baseUrl: Value(resolvedBaseUrl),
            modelId: Value(resolvedModelId),
            appLanguage: Value(resolvedLanguage),
            tokenCompression: Value(resolvedCompression),
            themeMode: Value(resolvedThemeMode),
            longTermMemoryEnabled: Value(resolvedMemoryEnabled),
            memoryModelId: Value(resolvedMemoryModelId),
            updatedAt: Value(now),
          ),
        );

    return RouterSettingsModel(
      baseUrl: resolvedBaseUrl,
      apiKey: apiKey,
      modelId: resolvedModelId,
      appLanguage: resolvedLanguage,
      tokenCompression: resolvedCompression,
      themeMode: resolvedThemeMode,
      longTermMemoryEnabled: resolvedMemoryEnabled,
      memoryModelId: resolvedMemoryModelId,
      updatedAt: now,
    );
  }

  /// Deletes the stored API key from encrypted storage and notifies reactive
  /// settings watchers.
  Future<void> clearApiKey() async {
    await _secureStorage.deleteApiKey();
    final existing = await (_db.select(
      _db.appSettings,
    )..where((t) => t.id.equals(AppDatabase.singletonRowId))).getSingleOrNull();
    final now = DateTime.now();
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion(
            id: const Value(AppDatabase.singletonRowId),
            baseUrl: Value(existing?.baseUrl ?? AppConstants.defaultBaseUrl),
            modelId: Value(existing?.modelId ?? AppConstants.defaultModelId),
            appLanguage: Value(
              AppLanguage.fromCode(existing?.appLanguage).code,
            ),
            tokenCompression: Value(
              TokenCompressionMode.fromCode(existing?.tokenCompression).code,
            ),
            themeMode: Value(
              AppThemePreference.fromCode(existing?.themeMode).code,
            ),
            longTermMemoryEnabled: Value(
              existing?.longTermMemoryEnabled ??
                  AppConstants.defaultLongTermMemoryEnabled,
            ),
            memoryModelId: Value(
              existing?.memoryModelId ?? AppConstants.defaultMemoryModelId,
            ),
            updatedAt: Value(now),
          ),
        );
  }

  RouterSettingsModel _mapRow(AppSetting? row, String? apiKey) {
    return RouterSettingsModel(
      baseUrl: row?.baseUrl ?? AppConstants.defaultBaseUrl,
      apiKey: apiKey ?? '',
      modelId: row?.modelId ?? AppConstants.defaultModelId,
      appLanguage: AppLanguage.fromCode(row?.appLanguage).code,
      tokenCompression: TokenCompressionMode.fromCode(row?.tokenCompression)
          .code,
      themeMode: AppThemePreference.fromCode(row?.themeMode).code,
      longTermMemoryEnabled:
          row?.longTermMemoryEnabled ??
          AppConstants.defaultLongTermMemoryEnabled,
      memoryModelId: row?.memoryModelId ?? AppConstants.defaultMemoryModelId,
      updatedAt: row?.updatedAt,
    );
  }
}
