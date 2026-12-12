import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/api_service.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/data/memory_manager.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_http_client.dart';
import '../../../helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 11, 12, 0);

  final character = CharacterModel(
    id: 'char-rina',
    name: 'Rina',
    language: 'id',
    createdAt: fixedTime,
    updatedAt: fixedTime,
  );

  final profile = UserProfileModel(
    id: 1,
    name: 'Dewanto',
    updatedAt: fixedTime,
  );

  const settingsWithDedicatedModel = RouterSettingsModel(
    baseUrl: AppConstants.defaultBaseUrl,
    apiKey: 'secret-key',
    modelId: 'gpt-4o',
    memoryModelId: 'gpt-4o-mini',
    longTermMemoryEnabled: true,
    appLanguage: 'id',
  );

  http.StreamedResponse jsonCompletionResponse(String content) {
    final body = jsonEncode(<String, dynamic>{
      'choices': <Map<String, dynamic>>[
        <String, dynamic>{
          'message': <String, dynamic>{'role': 'assistant', 'content': content},
          'finish_reason': 'stop',
        },
      ],
    });
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
      headers: const <String, String>{'content-type': 'application/json'},
    );
  }

  group('MemoryManager', () {
    test('skips when disabled or below 10-message interval, then extracts using memoryModelId at 10 messages', () async {
      final chatRepo = FakeChatRepository();
      final memoryRepo = FakeMemoryRepository();
      final capturedModels = <String>[];

      final apiService = ApiService(
        clientFactory: () => FakeHttpClient((request) async {
          final decoded = jsonDecode(
            (request as http.Request).body,
          ) as Map<String, dynamic>;
          capturedModels.add(decoded['model'] as String);
          return jsonCompletionResponse(
            'FACTS:\n'
            '- User suka kopi pahit tanpa gula.\n'
            '- User memiliki kucing bernama Mochi.\n'
            'SUMMARY:\n'
            'Dewanto dan Rina mengobrol santai soal kopi pahit dan kucing Mochi.',
          );
        }),
      );

      addTearDown(() {
        apiService.dispose();
        chatRepo.dispose();
        memoryRepo.dispose();
      });

      final manager = MemoryManager(
        memoryRepository: memoryRepo,
        chatRepository: chatRepo,
        apiService: apiService,
      );

      final session = await chatRepo.getOrCreateChatForCharacter(character);
      for (var i = 1; i <= 9; i++) {
        await chatRepo.addMessage(
          chatId: session.id,
          role: i.isOdd ? ChatRole.user : ChatRole.assistant,
          content: 'Pesan ke-$i',
        );
      }

      // Disabled -> skipped without hitting network.
      final disabledRes = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel.copyWith(
          longTermMemoryEnabled: false,
        ),
      );
      expect(disabledRes.status, MemoryJobStatus.skippedDisabled);
      expect(capturedModels, isEmpty);

      // 9 messages (< 10) -> skipped.
      final earlyRes = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel,
      );
      expect(earlyRes.status, MemoryJobStatus.skippedNotEnoughMessages);
      expect(capturedModels, isEmpty);

      // 10th message -> triggers background extraction on dedicated mini model!
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.assistant,
        content: 'Pesan ke-10 tentang kopi dan Mochi',
      );

      final result = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel,
      );

      expect(result.status, MemoryJobStatus.completed);
      expect(result.factsAdded, 2);
      expect(result.summaryAdded, isTrue);
      expect(result.coreCompressed, isFalse);
      expect(capturedModels, <String>['gpt-4o-mini']);

      final facts = await memoryRepo.getFacts(session.id);
      final summaries = await memoryRepo.getSummaries(session.id);
      final state = await memoryRepo.getMemoryState(session.id);
      expect(facts, hasLength(2));
      expect(summaries, hasLength(1));
      expect(state.lastProcessedSequence, 10);
    });

    test('triggers hierarchical compression once 4 rolling summaries accumulate and deletes merged summaries', () async {
      final chatRepo = FakeChatRepository();
      final memoryRepo = FakeMemoryRepository();
      final capturedBodies = <Map<String, dynamic>>[];

      var callIndex = 0;
      final apiService = ApiService(
        clientFactory: () => FakeHttpClient((request) async {
          final decoded = jsonDecode(
            (request as http.Request).body,
          ) as Map<String, dynamic>;
          capturedBodies.add(decoded);
          callIndex++;
          if (callIndex == 1) {
            return jsonCompletionResponse(
              'FACTS:\nNONE\nSUMMARY:\nRina dan Dewanto sepakat bertemu di kafe sore besok.',
            );
          }
          return jsonCompletionResponse(
            'Dewanto dan Rina makin akrab lewat obrolan rutin soal kopi pahit, kucing Mochi, rencana konser, dan janji bertemu di kafe sore.',
          );
        }),
      );

      addTearDown(() {
        apiService.dispose();
        chatRepo.dispose();
        memoryRepo.dispose();
      });

      final manager = MemoryManager(
        memoryRepository: memoryRepo,
        chatRepository: chatRepo,
        apiService: apiService,
      );

      final session = await chatRepo.getOrCreateChatForCharacter(character);
      // Pre-seed 3 existing rolling summaries (sequences 1..30).
      for (var b = 0; b < 3; b++) {
        await memoryRepo.saveExtractionBatch(
          chatId: session.id,
          newFacts: const <String>[],
          rollingSummary: 'Ringkasan pendek batch ${b + 1}.',
          startSequence: b * 10 + 1,
          endSequence: (b + 1) * 10,
        );
      }
      // Add 40 messages so sequences 31..40 are unprocessed (10 new messages).
      for (var i = 1; i <= 40; i++) {
        await chatRepo.addMessage(
          chatId: session.id,
          role: i.isOdd ? ChatRole.user : ChatRole.assistant,
          content: 'Turn $i',
        );
      }

      final result = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel.copyWith(memoryModelId: ''),
      );

      expect(result.status, MemoryJobStatus.completed);
      expect(result.factsAdded, 0);
      expect(result.summaryAdded, isTrue);
      expect(result.coreCompressed, isTrue);
      // Call 1 = extraction, Call 2 = hierarchical compression (max_tokens = 150).
      expect(capturedBodies, hasLength(2));
      expect(
        capturedBodies[0]['model'],
        'gpt-4o',
      ); // Fallback to primary model.
      expect(capturedBodies[1]['max_tokens'], AppConstants.memoryCoreMaxTokens);

      final remainingSummaries = await memoryRepo.getSummaries(session.id);
      final state = await memoryRepo.getMemoryState(session.id);
      expect(remainingSummaries, isEmpty);
      expect(state.coreMemory, contains('Dewanto dan Rina makin akrab'));
    });

    test('discards stale in-flight background job if chat is invalidated mid-request', () async {
      final chatRepo = FakeChatRepository();
      final memoryRepo = FakeMemoryRepository();
      final gate = Completer<void>();

      final apiService = ApiService(
        clientFactory: () => FakeHttpClient((request) async {
          await gate.future;
          return jsonCompletionResponse(
            'FACTS:\n- Stale fact that must not persist.\nSUMMARY:\nStale summary.',
          );
        }),
      );

      addTearDown(() {
        apiService.dispose();
        chatRepo.dispose();
        memoryRepo.dispose();
      });

      final manager = MemoryManager(
        memoryRepository: memoryRepo,
        chatRepository: chatRepo,
        apiService: apiService,
      );

      final session = await chatRepo.getOrCreateChatForCharacter(character);
      for (var i = 1; i <= 10; i++) {
        await chatRepo.addMessage(
          chatId: session.id,
          role: i.isOdd ? ChatRole.user : ChatRole.assistant,
          content: 'Turn $i',
        );
      }

      final jobFuture = manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel,
      );

      // Wait a microtask so the job starts awaiting the HTTP request.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(manager.isProcessing(session.id), isTrue);

      // Simulate Reset Chat invalidating the active memory job.
      manager.invalidateChat(session.id);
      gate.complete();

      final outcome = await jobFuture;
      expect(outcome.status, MemoryJobStatus.discardedStale);
      expect(await memoryRepo.getFacts(session.id), isEmpty);
      expect(await memoryRepo.getSummaries(session.id), isEmpty);
    });

    test('handles API failure silently and applies failure cooldown', () async {
      final chatRepo = FakeChatRepository();
      final memoryRepo = FakeMemoryRepository();
      var attempts = 0;

      final apiService = ApiService(
        clientFactory: () => FakeHttpClient((request) async {
          attempts++;
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{"error":"Rate limit"}')),
            429,
          );
        }),
      );

      addTearDown(() {
        apiService.dispose();
        chatRepo.dispose();
        memoryRepo.dispose();
      });

      final manager = MemoryManager(
        memoryRepository: memoryRepo,
        chatRepository: chatRepo,
        apiService: apiService,
        failureCooldown: const Duration(minutes: 5),
      );

      final session = await chatRepo.getOrCreateChatForCharacter(character);
      for (var i = 1; i <= 10; i++) {
        await chatRepo.addMessage(
          chatId: session.id,
          role: i.isOdd ? ChatRole.user : ChatRole.assistant,
          content: 'Turn $i',
        );
      }

      final first = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel,
      );
      expect(first.status, MemoryJobStatus.failed);
      expect(attempts, 1);

      // Immediate retry should respect cooldown without spamming API.
      final second = await manager.processIfEligible(
        chatId: session.id,
        character: character,
        userProfile: profile,
        settings: settingsWithDedicatedModel,
      );
      expect(second.status, MemoryJobStatus.skippedCooldown);
      expect(attempts, 1);
    });
  });
}
