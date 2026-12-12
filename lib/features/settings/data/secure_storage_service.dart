import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/constants/app_constants.dart';

/// Encrypted storage wrapper for persisting the user's API key.
///
/// Uses the default `FlutterSecureStorage` configuration for
/// `flutter_secure_storage 11.x` (Tink AES-GCM + Android KeyStore RSA OAEP),
/// paired with a lightweight in-memory session cache to avoid redundant
/// Android Keystore platform-channel decryptions on every chat turn.
class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  bool _hasLoadedCache = false;
  String? _cachedApiKey;

  /// Reads the stored API key (served from memory cache after the first read),
  /// or returns `null` if not set.
  Future<String?> readApiKey() async {
    if (_hasLoadedCache) {
      return _cachedApiKey;
    }
    final value = await _storage.read(key: AppConstants.apiKeyStorageKey);
    _cachedApiKey = value;
    _hasLoadedCache = true;
    return value;
  }

  /// Writes [apiKey] to encrypted storage and updates the in-memory cache.
  /// Deletes the entry if blank.
  Future<void> writeApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await deleteApiKey();
      return;
    }
    await _storage.write(key: AppConstants.apiKeyStorageKey, value: trimmed);
    _cachedApiKey = trimmed;
    _hasLoadedCache = true;
  }

  /// Removes any persisted API key from encrypted storage and clears the cache.
  Future<void> deleteApiKey() async {
    await _storage.delete(key: AppConstants.apiKeyStorageKey);
    _cachedApiKey = null;
    _hasLoadedCache = true;
  }
}
