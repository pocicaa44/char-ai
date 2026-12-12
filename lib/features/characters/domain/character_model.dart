import '../../../core/constants/app_constants.dart';

/// Immutable domain model representing a custom AI character persona.
class CharacterModel {
  const CharacterModel({
    required this.id,
    required this.name,
    this.avatarPath,
    this.description = '',
    this.personality = '',
    this.scenario = '',
    this.speakingStyle = '',
    this.firstMessage = '',
    this.exampleDialogue = '',
    this.language = AppConstants.defaultCharacterLanguage,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String? avatarPath;
  final String description;
  final String personality;
  final String scenario;
  final String speakingStyle;
  final String firstMessage;
  final String exampleDialogue;
  final String language;
  final DateTime createdAt;
  final DateTime updatedAt;

  CharacterModel copyWith({
    String? id,
    String? name,
    String? avatarPath,
    bool clearAvatarPath = false,
    String? description,
    String? personality,
    String? scenario,
    String? speakingStyle,
    String? firstMessage,
    String? exampleDialogue,
    String? language,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CharacterModel(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarPath: clearAvatarPath ? null : (avatarPath ?? this.avatarPath),
      description: description ?? this.description,
      personality: personality ?? this.personality,
      scenario: scenario ?? this.scenario,
      speakingStyle: speakingStyle ?? this.speakingStyle,
      firstMessage: firstMessage ?? this.firstMessage,
      exampleDialogue: exampleDialogue ?? this.exampleDialogue,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CharacterModel &&
        other.id == id &&
        other.name == name &&
        other.avatarPath == avatarPath &&
        other.description == description &&
        other.personality == personality &&
        other.scenario == scenario &&
        other.speakingStyle == speakingStyle &&
        other.firstMessage == firstMessage &&
        other.exampleDialogue == exampleDialogue &&
        other.language == language &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    avatarPath,
    description,
    personality,
    scenario,
    speakingStyle,
    firstMessage,
    exampleDialogue,
    language,
    createdAt,
    updatedAt,
  );

  @override
  String toString() =>
      'CharacterModel(id: $id, name: $name, language: $language, updatedAt: $updatedAt)';
}
