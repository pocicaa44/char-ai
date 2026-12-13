import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../characters/domain/character_model.dart';
import '../../profile/domain/user_profile_model.dart';
import '../domain/chat_models.dart';
import 'prompt_builder.dart';

/// Repository managing persistent per-character chat sessions and ordered
/// message history.
class ChatRepository {
  ChatRepository(this._db, {PromptBuilder? promptBuilder, Uuid? uuid})
    : _promptBuilder = promptBuilder ?? const PromptBuilder(),
      _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final PromptBuilder _promptBuilder;
  final Uuid _uuid;

  /// Returns the single persistent chat session for [character], creating it
  /// (and inserting the formatted `firstMessage` greeting when non-empty) if it
  /// does not exist yet.
  Future<ChatSession> getOrCreateChatForCharacter(
    CharacterModel character, {
    UserProfileModel? userProfile,
  }) {
    return _db.transaction(() async {
      final existing = await (_db.select(
        _db.chats,
      )..where((t) => t.characterId.equals(character.id))).getSingleOrNull();

      if (existing != null) {
        return _mapChatRow(existing);
      }

      final now = DateTime.now();
      final chatId = _uuid.v4();
      final title = character.name.trim();

      await _db
          .into(_db.chats)
          .insert(
            ChatsCompanion.insert(
              id: chatId,
              characterId: character.id,
              title: Value(title),
              createdAt: now,
              updatedAt: now,
            ),
          );

      final formattedGreeting = _promptBuilder.formatFirstMessage(
        character: character,
        userProfile: userProfile,
      );
      if (formattedGreeting.isNotEmpty) {
        await _db
            .into(_db.messages)
            .insert(
              MessagesCompanion.insert(
                id: _uuid.v4(),
                chatId: chatId,
                role: ChatRole.assistant.value,
                content: formattedGreeting,
                createdAt: now,
                sequence: const Value(1),
              ),
            );
      }

      return ChatSession(
        id: chatId,
        characterId: character.id,
        title: title,
        createdAt: now,
        updatedAt: now,
      );
    });
  }

  /// Returns an existing chat session for [characterId], or `null` if none exists.
  Future<ChatSession?> getChatForCharacter(String characterId) async {
    final row = await (_db.select(
      _db.chats,
    )..where((t) => t.characterId.equals(characterId))).getSingleOrNull();
    return row == null ? null : _mapChatRow(row);
  }

  /// Watches all messages in [chatId] ordered strictly by `sequence ASC`, then
  /// `createdAt ASC`.
  Stream<List<ChatMessageModel>> watchMessages(String chatId) {
    return (_db.select(_db.messages)
          ..where((t) => t.chatId.equals(chatId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sequence),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch()
        .map((rows) => rows.map(_mapMessageRow).toList(growable: false));
  }

  /// Returns all messages in [chatId] ordered strictly by `sequence ASC`, then
  /// `createdAt ASC`.
  Future<List<ChatMessageModel>> getMessages(String chatId) async {
    final rows =
        await (_db.select(_db.messages)
              ..where((t) => t.chatId.equals(chatId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.sequence),
                (t) => OrderingTerm.asc(t.createdAt),
              ]))
            .get();
    return rows.map(_mapMessageRow).toList(growable: false);
  }

  /// Appends a message to [chatId] inside a transaction, assigning a strictly
  /// monotonic `sequence` and refreshing `Chats.updatedAt`.
  Future<ChatMessageModel> addMessage({
    required String chatId,
    required ChatRole role,
    required String content,
  }) {
    return _db.transaction(() async {
      final maxSeqExpr = _db.messages.sequence.max();
      final maxSeqQuery = _db.selectOnly(_db.messages)
        ..addColumns([maxSeqExpr])
        ..where(_db.messages.chatId.equals(chatId));
      final maxSeqRow = await maxSeqQuery.getSingle();
      final nextSequence = (maxSeqRow.read(maxSeqExpr) ?? 0) + 1;

      final now = DateTime.now();
      final messageId = _uuid.v4();

      await _db
          .into(_db.messages)
          .insert(
            MessagesCompanion.insert(
              id: messageId,
              chatId: chatId,
              role: role.value,
              content: content,
              createdAt: now,
              sequence: Value(nextSequence),
            ),
          );

      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(updatedAt: Value(now)),
      );

      return ChatMessageModel(
        id: messageId,
        chatId: chatId,
        role: role,
        content: content,
        createdAt: now,
        sequence: nextSequence,
      );
    });
  }

  /// Transactionally updates a user-authored message's content and deletes all
  /// subsequent messages (`sequence > target.sequence`) in [chatId].
  ///
  /// Throws [ArgumentError] if [newContent] is blank, or [StateError] if the
  /// message does not exist in [chatId] or is not authored by the user.
  Future<ChatMessageModel> editUserMessageAndTruncateAfter({
    required String chatId,
    required String messageId,
    required String newContent,
  }) {
    final trimmed = newContent.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        newContent,
        'newContent',
        'Edited message content cannot be empty',
      );
    }

    return _db.transaction(() async {
      final row =
          await (_db.select(
                _db.messages,
              )..where((t) => t.id.equals(messageId) & t.chatId.equals(chatId)))
              .getSingleOrNull();
      if (row == null) {
        throw StateError('Message $messageId not found in chat $chatId.');
      }
      if (ChatRole.fromValue(row.role) != ChatRole.user) {
        throw StateError('Only user messages can be edited.');
      }

      final now = DateTime.now();
      await (_db.update(_db.messages)..where((t) => t.id.equals(messageId)))
          .write(MessagesCompanion(content: Value(trimmed)));
      await (_db.delete(_db.messages)..where(
            (t) =>
                t.chatId.equals(chatId) &
                t.sequence.isBiggerThanValue(row.sequence),
          ))
          .go();
      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(updatedAt: Value(now)),
      );

      return _mapMessageRow(row).copyWith(content: trimmed);
    });
  }

  /// Deletes a single message by [messageId] (e.g., before regenerating the
  /// last assistant reply).
  Future<void> deleteMessage(String messageId) async {
    await (_db.delete(_db.messages)..where((t) => t.id.equals(messageId))).go();
  }

  /// Transactionally clears all messages and Long-Term Memory records in
  /// [chatId], then re-inserts the character's formatted `firstMessage`
  /// greeting when non-empty.
  Future<void> resetChat({
    required String chatId,
    required CharacterModel character,
    UserProfileModel? userProfile,
  }) {
    return _db.transaction(() async {
      await (_db.delete(
        _db.messages,
      )..where((t) => t.chatId.equals(chatId))).go();
      await (_db.delete(
        _db.memoryFacts,
      )..where((t) => t.chatId.equals(chatId))).go();
      await (_db.delete(
        _db.memorySummaries,
      )..where((t) => t.chatId.equals(chatId))).go();
      await (_db.delete(
        _db.chatMemoryStates,
      )..where((t) => t.chatId.equals(chatId))).go();
      await _db.deleteMemoryFtsForChat(chatId);

      final now = DateTime.now();
      final formattedGreeting = _promptBuilder.formatFirstMessage(
        character: character,
        userProfile: userProfile,
      );

      if (formattedGreeting.isNotEmpty) {
        await _db
            .into(_db.messages)
            .insert(
              MessagesCompanion.insert(
                id: _uuid.v4(),
                chatId: chatId,
                role: ChatRole.assistant.value,
                content: formattedGreeting,
                createdAt: now,
                sequence: const Value(1),
              ),
            );
      }

      await (_db.update(_db.chats)..where((t) => t.id.equals(chatId))).write(
        ChatsCompanion(
          title: Value(character.name.trim()),
          updatedAt: Value(now),
        ),
      );
    });
  }

  ChatSession _mapChatRow(Chat row) {
    return ChatSession(
      id: row.id,
      characterId: row.characterId,
      title: row.title,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  ChatMessageModel _mapMessageRow(Message row) {
    return ChatMessageModel(
      id: row.id,
      chatId: row.chatId,
      role: ChatRole.fromValue(row.role),
      content: row.content,
      createdAt: row.createdAt,
      sequence: row.sequence,
    );
  }
}
