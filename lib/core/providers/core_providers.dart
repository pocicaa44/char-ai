import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/characters/data/character_avatar_service.dart';
import '../../features/characters/data/character_json_file_service.dart';
import '../../features/characters/data/character_repository.dart';
import '../../features/characters/domain/character_json_schema.dart';
import '../../features/chat/data/api_service.dart';
import '../../features/chat/data/chat_repository.dart';
import '../../features/chat/data/prompt_builder.dart';
import '../../features/memory/data/memory_manager.dart';
import '../../features/memory/data/memory_repository.dart';
import '../../features/memory/domain/memory_prompt_templates.dart';
import '../../features/memory/domain/memory_retriever.dart';
import '../../features/profile/data/user_profile_repository.dart';
import '../../features/settings/data/secure_storage_service.dart';
import '../../features/settings/data/settings_repository.dart';
import '../database/app_database.dart';

/// Singleton Drift database provider, closed automatically on container disposal.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Encrypted key-value storage service for the API key (with in-memory cache).
final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

/// Pure-Dart SillyTavern-style prompt builder.
final promptBuilderProvider = Provider<PromptBuilder>((ref) {
  return const PromptBuilder();
});

/// OpenAI-compatible SSE streaming service, disposed automatically.
final apiServiceProvider = Provider<ApiService>((ref) {
  final service = ApiService();
  ref.onDispose(service.dispose);
  return service;
});

/// Picks and compresses character profile photos into local app storage.
final characterAvatarServiceProvider = Provider<CharacterAvatarService>((ref) {
  return CharacterAvatarService();
});

/// Strict validator, parser, and template generator for character `.json` files.
final characterJsonValidatorProvider = Provider<CharacterJsonValidator>((ref) {
  return const CharacterJsonValidator();
});

/// Platform file picker and Downloads template saver for character JSON imports.
final characterJsonFileServiceProvider = Provider<CharacterJsonFileService>((
  ref,
) {
  return CharacterJsonFileService();
});

/// Character CRUD repository backed by Drift SQLite.
final characterRepositoryProvider = Provider<CharacterRepository>((ref) {
  return CharacterRepository(
    ref.watch(appDatabaseProvider),
    avatarService: ref.watch(characterAvatarServiceProvider),
  );
});

/// Persistent chat & message repository backed by Drift SQLite.
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    ref.watch(appDatabaseProvider),
    promptBuilder: ref.watch(promptBuilderProvider),
  );
});

/// Singleton local user persona profile repository backed by Drift SQLite.
final userProfileRepositoryProvider = Provider<UserProfileRepository>((ref) {
  return UserProfileRepository(ref.watch(appDatabaseProvider));
});

/// Combined 9router settings repository (Drift for non-secret settings +
/// encrypted secure storage for API key).
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(secureStorageServiceProvider),
  );
});

/// Pure-Dart bilingual relevance ranker and FTS5 query builder.
final memoryRetrieverProvider = Provider<MemoryRetriever>((ref) {
  return const MemoryRetriever();
});

/// Pure-Dart prompts & parsers for background memory extraction and core
/// memory compression.
final memoryPromptTemplatesProvider = Provider<MemoryPromptTemplates>((ref) {
  return const MemoryPromptTemplates();
});

/// Persistent Hybrid Long-Term Memory repository (Drift SQLite + FTS5).
final memoryRepositoryProvider = Provider<MemoryRepository>((ref) {
  return MemoryRepository(
    ref.watch(appDatabaseProvider),
    retriever: ref.watch(memoryRetrieverProvider),
  );
});

/// Non-blocking background Long-Term Memory extraction and hierarchical
/// summary compression manager.
final memoryManagerProvider = Provider<MemoryManager>((ref) {
  return MemoryManager(
    memoryRepository: ref.watch(memoryRepositoryProvider),
    chatRepository: ref.watch(chatRepositoryProvider),
    apiService: ref.watch(apiServiceProvider),
    promptBuilder: ref.watch(promptBuilderProvider),
    templates: ref.watch(memoryPromptTemplatesProvider),
  );
});
