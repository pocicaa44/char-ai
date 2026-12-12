import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../domain/user_profile_model.dart';

/// Reactive stream of the singleton local user persona profile.
final userProfileProvider = StreamProvider<UserProfileModel>((ref) {
  return ref.watch(userProfileRepositoryProvider).watchProfile();
});
