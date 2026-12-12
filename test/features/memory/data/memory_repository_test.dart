import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:char_ai/core/database/app_database.dart';
import 'package:char_ai/features/characters/data/character_repository.dart';
import 'package:char_ai/features/chat/data/chat_repository.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/data/memory_repository.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';

void main() {
  late AppDatabase db;
  late CharacterRepository characterRepo;
  late ChatRepository chatRepo;
  late MemoryRepository memoryRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    characterRepo = CharacterRepository(db);
    chatRepo = ChatRepository(db);
    memoryRepo = MemoryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('MemoryRepository (real SQLite + FTS5)', () {
    test('persists extracted facts, deduplicates, and retrieves only top relevant facts for query', () async {
      final character = await characterRepo.createCharacter(
        name: 'Rina',
        firstMessage: 'Halo {{user}}!',
      );
      final session = await chatRepo.getOrCreateChatForCharacter(character);

      final added1 = await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>[
          'User suka kopi pahit tanpa gula.',
          'Karakter berjanji menemani user ke konser bulan depan.',
          'User memiliki kucing bernama Mochi.',
        ],
        rollingSummary:
            'User dan Rina membahas kopi, kucing Mochi, dan rencana konser.',
        startSequence: 1,
        endSequence: 10,
      );
      expect(added1, 3);

      // Re-inserting exact or near-duplicate facts should skip them.
      final added2 = await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>[
          '- User suka kopi pahit tanpa gula',
          'User tinggal di Bandung.',
        ],
        rollingSummary: 'User bercerita bahwa ia tinggal di Bandung.',
        startSequence: 11,
        endSequence: 20,
      );
      expect(added2, 1);

      final allFacts = await memoryRepo.getFacts(session.id);
      expect(allFacts, hasLength(4));

      final state = await memoryRepo.getMemoryState(session.id);
      expect(state.lastProcessedSequence, 20);

      // Selective injection: query about coffee retrieves ONLY the coffee fact.
      final coffeeCtx = await memoryRepo.retrieveRelevantContext(
        chatId: session.id,
        queryText: 'Lagi pengen ngopi nih',
        maxFacts: 3,
      );
      expect(coffeeCtx.relevantFacts, <String>[
        'User suka kopi pahit tanpa gula.',
      ]);
      expect(coffeeCtx.rollingSummary, contains('Bandung'));
      expect(coffeeCtx.lastProcessedSequence, 20);

      // Selective injection: query about cat retrieves ONLY Mochi fact.
      final catCtx = await memoryRepo.retrieveRelevantContext(
        chatId: session.id,
        queryText: 'Kucingku Mochi lagi manja banget',
        maxFacts: 3,
      );
      expect(catCtx.relevantFacts, <String>[
        'User memiliki kucing bernama Mochi.',
      ]);
    });

    test('applies hierarchical compression into Core Memory and deletes merged rolling summaries', () async {
      final character = await characterRepo.createCharacter(name: 'Aria');
      final session = await chatRepo.getOrCreateChatForCharacter(character);

      for (var batch = 0; batch < 4; batch++) {
        await memoryRepo.saveExtractionBatch(
          chatId: session.id,
          newFacts: const <String>[],
          rollingSummary: 'Short summary batch ${batch + 1}.',
          startSequence: batch * 10 + 1,
          endSequence: (batch + 1) * 10,
        );
      }

      final before = await memoryRepo.getSummaries(session.id);
      expect(before, hasLength(4));

      await memoryRepo.applyHierarchicalCompression(
        chatId: session.id,
        compressedCoreMemory:
            'Aria and User built strong rapport over four conversations.',
        mergedSummaryIds: before.map((s) => s.id).toList(growable: false),
      );

      final afterSummaries = await memoryRepo.getSummaries(session.id);
      final afterState = await memoryRepo.getMemoryState(session.id);
      expect(afterSummaries, isEmpty);
      expect(
        afterState.coreMemory,
        'Aria and User built strong rapport over four conversations.',
      );
      expect(afterState.lastProcessedSequence, 40);
    });

    test('resetChat and deleteCharacter cleanly wipe all Long-Term Memory and FTS5 entries', () async {
      final character = await characterRepo.createCharacter(
        name: 'Aria',
        firstMessage: 'Hi {{user}}!',
      );
      final profile = UserProfileModel(
        name: 'Dewanto',
        updatedAt: DateTime.utc(2026, 12, 11),
      );
      final session = await chatRepo.getOrCreateChatForCharacter(
        character,
        userProfile: profile,
      );
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.user,
        content: 'Aku suka kopi pahit.',
      );
      await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>['User suka kopi pahit tanpa gula.'],
        rollingSummary: 'User discussed coffee.',
        startSequence: 1,
        endSequence: 2,
      );
      await memoryRepo.applyHierarchicalCompression(
        chatId: session.id,
        compressedCoreMemory: 'Core summary before reset.',
        mergedSummaryIds: const <String>[],
      );

      await chatRepo.resetChat(
        chatId: session.id,
        character: character,
        userProfile: profile,
      );

      expect(await memoryRepo.getFacts(session.id), isEmpty);
      expect(await memoryRepo.getSummaries(session.id), isEmpty);
      expect((await memoryRepo.getMemoryState(session.id)).coreMemory, isEmpty);
      expect(
        (await memoryRepo.getMemoryState(session.id)).lastProcessedSequence,
        0,
      );
      final retrievedAfterReset = await memoryRepo.retrieveRelevantContext(
        chatId: session.id,
        queryText: 'kopi pahit',
      );
      expect(retrievedAfterReset.isEmpty, isTrue);

      // Re-populate and verify character cascade deletion also clears memory.
      await memoryRepo.addManualFact(
        chatId: session.id,
        content: 'User loves jazz concerts.',
      );
      expect(await memoryRepo.getFacts(session.id), hasLength(1));

      await characterRepo.deleteCharacter(character.id);
      expect(await memoryRepo.getFacts(session.id), isEmpty);
    });
  });
}
