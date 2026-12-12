import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../domain/user_profile_model.dart';

/// Repository managing the singleton local user persona profile (`id = 1`).
class UserProfileRepository {
  UserProfileRepository(this._db);

  final AppDatabase _db;

  static final DateTime _defaultUpdatedAt = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );

  /// Watches the singleton user persona profile reactively.
  Stream<UserProfileModel> watchProfile() {
    return (_db.select(_db.userProfiles)
          ..where((t) => t.id.equals(AppDatabase.singletonRowId)))
        .watchSingleOrNull()
        .map(_mapRow);
  }

  /// Returns the singleton user persona profile, or default values if unsaved.
  Future<UserProfileModel> getProfile() async {
    final row = await (_db.select(
      _db.userProfiles,
    )..where((t) => t.id.equals(AppDatabase.singletonRowId))).getSingleOrNull();
    return _mapRow(row);
  }

  /// Saves the singleton user persona profile (`id = 1`).
  Future<UserProfileModel> saveProfile({
    required String name,
    required String personaContext,
  }) async {
    final normalizedName = name.trim().isEmpty
        ? AppConstants.defaultUserName
        : name.trim();
    final normalizedContext = personaContext.trim();
    final now = DateTime.now();

    await _db
        .into(_db.userProfiles)
        .insertOnConflictUpdate(
          UserProfilesCompanion(
            id: const Value(AppDatabase.singletonRowId),
            name: Value(normalizedName),
            personaContext: Value(normalizedContext),
            updatedAt: Value(now),
          ),
        );

    return UserProfileModel(
      id: AppDatabase.singletonRowId,
      name: normalizedName,
      personaContext: normalizedContext,
      updatedAt: now,
    );
  }

  UserProfileModel _mapRow(UserProfile? row) {
    if (row == null) {
      return UserProfileModel(
        id: AppDatabase.singletonRowId,
        name: AppConstants.defaultUserName,
        personaContext: '',
        updatedAt: _defaultUpdatedAt,
      );
    }

    return UserProfileModel(
      id: row.id,
      name: row.name,
      personaContext: row.personaContext,
      updatedAt: row.updatedAt,
    );
  }
}
