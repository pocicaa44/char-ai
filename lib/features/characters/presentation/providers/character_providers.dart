import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../domain/character_model.dart';

/// Reactive stream of all locally saved characters ordered by recent updates.
final charactersStreamProvider = StreamProvider<List<CharacterModel>>((ref) {
  return ref.watch(characterRepositoryProvider).watchAllCharacters();
});

/// Reactive stream of a single character by ID, emitting `null` if deleted.
final characterByIdProvider = StreamProvider.autoDispose
    .family<CharacterModel?, String>((ref, characterId) {
      return ref
          .watch(characterRepositoryProvider)
          .watchCharacterById(characterId);
    });
