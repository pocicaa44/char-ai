/// Message author role aligned with OpenAI-compatible chat payloads.
enum ChatRole {
  user,
  assistant,
  system;

  /// Wire/storage representation (`'user'`, `'assistant'`, `'system'`).
  String get value => name;

  /// Parses a stored or serialized role string into a [ChatRole].
  static ChatRole fromValue(String value) {
    return switch (value.trim().toLowerCase()) {
      'user' => ChatRole.user,
      'assistant' => ChatRole.assistant,
      'system' => ChatRole.system,
      _ => throw ArgumentError.value(value, 'value', 'Unknown ChatRole value'),
    };
  }
}

/// Immutable domain model representing a persistent chat session for a character.
class ChatSession {
  const ChatSession({
    required this.id,
    required this.characterId,
    this.title = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String characterId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  ChatSession copyWith({
    String? id,
    String? characterId,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatSession(
      id: id ?? this.id,
      characterId: characterId ?? this.characterId,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatSession &&
        other.id == id &&
        other.characterId == characterId &&
        other.title == title &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, characterId, title, createdAt, updatedAt);

  @override
  String toString() =>
      'ChatSession(id: $id, characterId: $characterId, title: $title)';
}

/// Immutable domain model representing a single turn inside a [ChatSession].
class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.chatId,
    required this.role,
    required this.content,
    required this.createdAt,
    this.sequence = 0,
  });

  final String id;
  final String chatId;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final int sequence;

  bool get isUser => role == ChatRole.user;
  bool get isAssistant => role == ChatRole.assistant;
  bool get isSystem => role == ChatRole.system;

  ChatMessageModel copyWith({
    String? id,
    String? chatId,
    ChatRole? role,
    String? content,
    DateTime? createdAt,
    int? sequence,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      role: role ?? this.role,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      sequence: sequence ?? this.sequence,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMessageModel &&
        other.id == id &&
        other.chatId == chatId &&
        other.role == role &&
        other.content == content &&
        other.createdAt == createdAt &&
        other.sequence == sequence;
  }

  @override
  int get hashCode =>
      Object.hash(id, chatId, role, content, createdAt, sequence);

  @override
  String toString() =>
      'ChatMessageModel(id: $id, chatId: $chatId, role: ${role.value}, sequence: $sequence)';
}
