import '../../../core/constants/app_constants.dart';

/// Immutable domain model representing the local singleton user persona.
class UserProfileModel {
  const UserProfileModel({
    this.id = 1,
    this.name = AppConstants.defaultUserName,
    this.personaContext = '',
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String personaContext;
  final DateTime updatedAt;

  /// Returns the trimmed display name, falling back to [AppConstants.defaultUserName].
  String get effectiveName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? AppConstants.defaultUserName : trimmed;
  }

  /// True if the user configured either a custom display name or persona context.
  bool get hasCustomPersona {
    final trimmedName = name.trim();
    return personaContext.trim().isNotEmpty ||
        (trimmedName.isNotEmpty && trimmedName != AppConstants.defaultUserName);
  }

  UserProfileModel copyWith({
    int? id,
    String? name,
    String? personaContext,
    DateTime? updatedAt,
  }) {
    return UserProfileModel(
      id: id ?? this.id,
      name: name ?? this.name,
      personaContext: personaContext ?? this.personaContext,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfileModel &&
        other.id == id &&
        other.name == name &&
        other.personaContext == personaContext &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, name, personaContext, updatedAt);

  @override
  String toString() =>
      'UserProfileModel(id: $id, name: $name, updatedAt: $updatedAt)';
}
