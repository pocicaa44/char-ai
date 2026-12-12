import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/app_language.dart';
import '../domain/character_model.dart';
import 'character_avatar_service.dart';

/// Repository for local CRUD operations on custom AI characters.
class CharacterRepository {
  CharacterRepository(this._db, {Uuid? uuid, this._avatarService})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;
  final CharacterAvatarService? _avatarService;

  /// Watches all characters sorted by `updatedAt DESC`, then `createdAt DESC`.
  Stream<List<CharacterModel>> watchAllCharacters() {
    return (_db.select(_db.characters)..orderBy([
          (t) => OrderingTerm.desc(t.updatedAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .watch()
        .map((rows) => rows.map(_mapRow).toList(growable: false));
  }

  /// Returns all characters sorted by `updatedAt DESC`, then `createdAt DESC`.
  Future<List<CharacterModel>> getAllCharacters() async {
    final rows =
        await (_db.select(_db.characters)..orderBy([
              (t) => OrderingTerm.desc(t.updatedAt),
              (t) => OrderingTerm.desc(t.createdAt),
            ]))
            .get();
    return rows.map(_mapRow).toList(growable: false);
  }

  /// Watches a single character by [id], emitting `null` if deleted or absent.
  Stream<CharacterModel?> watchCharacterById(String id) {
    return (_db.select(_db.characters)..where((t) => t.id.equals(id)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapRow(row));
  }

  /// Loads a single character by [id], or returns `null` if not found.
  Future<CharacterModel?> getCharacterById(String id) async {
    final row = await (_db.select(
      _db.characters,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _mapRow(row);
  }

  /// Creates and persists a new character with a generated UUID v4 identifier.
  Future<CharacterModel> createCharacter({
    required String name,
    String? avatarPath,
    String description = '',
    String personality = '',
    String scenario = '',
    String speakingStyle = '',
    String firstMessage = '',
    String exampleDialogue = '',
    String language = AppConstants.defaultCharacterLanguage,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Character name cannot be empty');
    }

    final now = DateTime.now();
    final id = _uuid.v4();
    final normalizedAvatar = _normalizeOptional(avatarPath);
    final normalizedLanguage = CharacterLanguage.normalizeCode(language);

    await _db
        .into(_db.characters)
        .insert(
          CharactersCompanion.insert(
            id: id,
            name: normalizedName,
            avatarPath: Value(normalizedAvatar),
            description: Value(description.trim()),
            personality: Value(personality.trim()),
            scenario: Value(scenario.trim()),
            speakingStyle: Value(speakingStyle.trim()),
            firstMessage: Value(firstMessage.trim()),
            exampleDialogue: Value(exampleDialogue.trim()),
            language: Value(normalizedLanguage),
            createdAt: now,
            updatedAt: now,
          ),
        );

    return CharacterModel(
      id: id,
      name: normalizedName,
      avatarPath: normalizedAvatar,
      description: description.trim(),
      personality: personality.trim(),
      scenario: scenario.trim(),
      speakingStyle: speakingStyle.trim(),
      firstMessage: firstMessage.trim(),
      exampleDialogue: exampleDialogue.trim(),
      language: normalizedLanguage,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Updates an existing character in-place (preserving associated chats and
  /// messages) and refreshes `updatedAt`.
  Future<CharacterModel> updateCharacter(CharacterModel character) async {
    final normalizedName = character.name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(
        character.name,
        'character.name',
        'Character name cannot be empty',
      );
    }

    final existingRow = await (_db.select(
      _db.characters,
    )..where((t) => t.id.equals(character.id))).getSingleOrNull();

    final now = DateTime.now();
    final normalizedAvatar = _normalizeOptional(character.avatarPath);
    final normalizedLanguage = CharacterLanguage.normalizeCode(
      character.language,
    );

    final updated = character.copyWith(
      name: normalizedName,
      avatarPath: normalizedAvatar,
      clearAvatarPath: normalizedAvatar == null,
      description: character.description.trim(),
      personality: character.personality.trim(),
      scenario: character.scenario.trim(),
      speakingStyle: character.speakingStyle.trim(),
      firstMessage: character.firstMessage.trim(),
      exampleDialogue: character.exampleDialogue.trim(),
      language: normalizedLanguage,
      updatedAt: now,
    );

    await (_db.update(
      _db.characters,
    )..where((t) => t.id.equals(updated.id))).write(
      CharactersCompanion(
        name: Value(updated.name),
        avatarPath: Value(updated.avatarPath),
        description: Value(updated.description),
        personality: Value(updated.personality),
        scenario: Value(updated.scenario),
        speakingStyle: Value(updated.speakingStyle),
        firstMessage: Value(updated.firstMessage),
        exampleDialogue: Value(updated.exampleDialogue),
        language: Value(updated.language),
        updatedAt: Value(updated.updatedAt),
      ),
    );

    final previousAvatar = existingRow?.avatarPath;
    if (previousAvatar != null && previousAvatar != normalizedAvatar) {
      await _avatarService?.deleteManagedAvatar(previousAvatar);
    }

    return updated;
  }

  /// Deletes a character by [id], removing any managed local avatar copy and
  /// FTS5 memory index entries. Associated chat sessions, messages, and memory
  /// tables are cascade-deleted via SQLite foreign keys (`ON DELETE CASCADE`).
  Future<void> deleteCharacter(String id) async {
    final existingRow = await (_db.select(
      _db.characters,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    final relatedChats = await (_db.select(
      _db.chats,
    )..where((t) => t.characterId.equals(id))).get();

    await _db.transaction(() async {
      for (final chat in relatedChats) {
        await _db.deleteMemoryFtsForChat(chat.id);
      }
      await (_db.delete(_db.characters)..where((t) => t.id.equals(id))).go();
    });

    if (existingRow?.avatarPath != null) {
      await _avatarService?.deleteManagedAvatar(existingRow!.avatarPath);
    }
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  CharacterModel _mapRow(Character row) {
    return CharacterModel(
      id: row.id,
      name: row.name,
      avatarPath: row.avatarPath,
      description: row.description,
      personality: row.personality,
      scenario: row.scenario,
      speakingStyle: row.speakingStyle,
      firstMessage: row.firstMessage,
      exampleDialogue: row.exampleDialogue,
      language: CharacterLanguage.normalizeCode(row.language),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
