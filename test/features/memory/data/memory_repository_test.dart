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

    test('editUserMessageAndTruncateAfter updates user message, truncates subsequent messages, and rejects assistant messages', () async {
      final character = await characterRepo.createCharacter(
        name: 'Aria',
        firstMessage: 'Hi {{user}}!',
      );
      final session = await chatRepo.getOrCreateChatForCharacter(character);
      final u1 = await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.user,
        content: 'First question',
      );
      final a1 = await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.assistant,
        content: 'First answer',
      );
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.user,
        content: 'Follow-up question',
      );
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.assistant,
        content: 'Follow-up answer',
      );

      // Editing an assistant message must be rejected.
      await expectLater(
        () => chatRepo.editUserMessageAndTruncateAfter(
          chatId: session.id,
          messageId: a1.id,
          newContent: 'Tampered assistant text',
        ),
        throwsStateError,
      );

      // Editing u1 updates u1 and deletes a1 + follow-up turns, keeping greeting.
      final edited = await chatRepo.editUserMessageAndTruncateAfter(
        chatId: session.id,
        messageId: u1.id,
        newContent: '  Updated first question  ',
      );
      expect(edited.id, u1.id);
      expect(edited.sequence, u1.sequence);
      expect(edited.content, 'Updated first question');

      final remaining = await chatRepo.getMessages(session.id);
      expect(remaining, hasLength(2));
      expect(remaining[0].role, ChatRole.assistant);
      expect(remaining[0].sequence, 1);
      expect(remaining[1].id, u1.id);
      expect(remaining[1].content, 'Updated first question');
      expect(remaining[1].sequence, 2);

      // Next appended reply gets strictly monotonic sequence 3.
      final freshReply = await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.assistant,
        content: 'Fresh answer',
      );
      expect(freshReply.sequence, 3);
    });

    test('rollbackFromSequence removes affected facts, FTS5 entries, summaries, and tainted core memory while preserving earlier & manual memory', () async {
      final character = await characterRepo.createCharacter(name: 'Rina');
      final session = await chatRepo.getOrCreateChatForCharacter(character);

      // Manual fact (sourceSequence == 0) must always survive rollbacks.
      await memoryRepo.addManualFact(
        chatId: session.id,
        content: 'User is allergic to peanuts.',
      );

      // Batch 1 (1..10) and Batch 2 (11..20)
      await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>['User loves black coffee.'],
        rollingSummary: 'Batch 1 coffee chat.',
        startSequence: 1,
        endSequence: 10,
      );
      await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>['User adopted a puppy named Astro.'],
        rollingSummary: 'Batch 2 puppy chat.',
        startSequence: 11,
        endSequence: 20,
      );

      // Roll back from sequence 15 -> removes batch 2 fact + FTS5 + summary, keeps batch 1 + manual.
      final partialRollback = await memoryRepo.rollbackFromSequence(
        chatId: session.id,
        fromSequence: 15,
      );
      expect(partialRollback.didRollback, isTrue);
      expect(partialRollback.factsRemoved, 1);
      expect(partialRollback.summariesRemoved, 1);
      expect(partialRollback.coreMemoryCleared, isFalse);
      expect(partialRollback.previousProcessedSequence, 20);
      expect(partialRollback.newProcessedSequence, 10);

      final factsAfterPartial = await memoryRepo.getFacts(session.id);
      expect(
        factsAfterPartial.map((f) => f.content),
        unorderedEquals(<String>[
          'User is allergic to peanuts.',
          'User loves black coffee.',
        ]),
      );
      final summariesAfterPartial = await memoryRepo.getSummaries(session.id);
      expect(summariesAfterPartial, hasLength(1));
      expect(summariesAfterPartial.single.endSequence, 10);

      // Verify FTS5 index no longer returns the deleted puppy fact.
      final puppyCtx = await memoryRepo.retrieveRelevantContext(
        chatId: session.id,
        queryText: 'How is puppy Astro doing?',
      );
      expect(puppyCtx.relevantFacts, isEmpty);
      final coffeeCtx = await memoryRepo.retrieveRelevantContext(
        chatId: session.id,
        queryText: 'Want some black coffee?',
      );
      expect(coffeeCtx.relevantFacts, <String>['User loves black coffee.']);

      // Now compress batch 1 into Core Memory (covering 1..10), then add batch 2 (11..20).
      await memoryRepo.applyHierarchicalCompression(
        chatId: session.id,
        compressedCoreMemory: 'User and Rina bonded over black coffee.',
        mergedSummaryIds: summariesAfterPartial.map((s) => s.id).toList(),
      );
      await memoryRepo.saveExtractionBatch(
        chatId: session.id,
        newFacts: const <String>['User bought a red bicycle.'],
        rollingSummary: 'Batch 2 bicycle chat.',
        startSequence: 11,
        endSequence: 20,
      );

      // Roll back from sequence 12 (> coreCoveredThrough=10) -> Core Memory preserved!
      final postCoreRollback = await memoryRepo.rollbackFromSequence(
        chatId: session.id,
        fromSequence: 12,
      );
      expect(postCoreRollback.coreMemoryCleared, isFalse);
      expect(postCoreRollback.factsRemoved, 1);
      expect(postCoreRollback.summariesRemoved, 1);
      expect(postCoreRollback.newProcessedSequence, 10);
      expect(
        (await memoryRepo.getMemoryState(session.id)).coreMemory,
        'User and Rina bonded over black coffee.',
      );

      // Roll back from sequence 5 (<= coreCoveredThrough=10) -> Core Memory cleared & seq reset to 0, manual fact preserved!
      final coreRollback = await memoryRepo.rollbackFromSequence(
        chatId: session.id,
        fromSequence: 5,
      );
      expect(coreRollback.didRollback, isTrue);
      expect(coreRollback.coreMemoryCleared, isTrue);
      expect(coreRollback.factsRemoved, 1);
      expect(coreRollback.newProcessedSequence, 0);

      final finalState = await memoryRepo.getMemoryState(session.id);
      expect(finalState.coreMemory, isEmpty);
      expect(finalState.lastProcessedSequence, 0);
      final remainingFacts = await memoryRepo.getFacts(session.id);
      expect(remainingFacts.map((f) => f.content), <String>[
        'User is allergic to peanuts.',
      ]);
    });
  });
}
