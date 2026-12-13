import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/api_service.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/chat/presentation/providers/chat_controller.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_http_client.dart';
import '../../../helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 11, 12, 0);

  test('ChatController selectively injects only relevant facts into payload and triggers background extraction at 10 messages', () async {
    final rina = CharacterModel(
      id: 'char-rina',
      name: 'Rina',
      personality: 'Hangat dan santai.',
      language: 'id',
      createdAt: fixedTime,
      updatedAt: fixedTime,
    );
    final profile = UserProfileModel(
      id: 1,
      name: 'Dewanto',
      updatedAt: fixedTime,
    );

    final characterRepo = FakeCharacterRepository(
      initialCharacters: <CharacterModel>[rina],
    );
    final userProfileRepo = FakeUserProfileRepository(initialProfile: profile);
    final chatRepo = FakeChatRepository();
    final memoryRepo = FakeMemoryRepository();
    final settingsRepo = FakeSettingsRepository(
      initialSettings: const RouterSettingsModel(
        baseUrl: AppConstants.defaultBaseUrl,
        apiKey: 'secret-key',
        modelId: 'gpt-4o',
        memoryModelId: 'gpt-4o-mini',
        appLanguage: 'id',
        tokenCompression: 'balanced',
        longTermMemoryEnabled: true,
      ),
    );

    final session = await chatRepo.getOrCreateChatForCharacter(
      rina,
      userProfile: profile,
    );
    // Pre-populate 8 messages so sending 1 user turn + 1 assistant reply = 10 messages!
    for (var i = 1; i <= 8; i++) {
      await chatRepo.addMessage(
        chatId: session.id,
        role: i.isOdd ? ChatRole.user : ChatRole.assistant,
        content: 'Obrolan lama ke-$i',
      );
    }
    // Seed Fact Book with 3 facts (only coffee should be injected for "ngopi").
    await memoryRepo.addManualFact(
      chatId: session.id,
      content: 'User suka kopi pahit tanpa gula.',
    );
    await memoryRepo.addManualFact(
      chatId: session.id,
      content: 'User memiliki kucing bernama Mochi.',
    );
    await memoryRepo.addManualFact(
      chatId: session.id,
      content: 'Karakter berjanji menemani user ke konser bulan depan.',
    );

    final recordedPayloads = <Map<String, dynamic>>[];
    final backgroundJobDone = Completer<void>();

    final apiService = ApiService(
      clientFactory: () => FakeHttpClient((request) async {
        final body =
            jsonDecode((request as http.Request).body) as Map<String, dynamic>;
        recordedPayloads.add(body);

        if (body['stream'] == true) {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(<List<int>>[
              sseDeltaBytes(
                '*tersenyum* Kopi hitam tanpa gula seperti biasa ya?',
              ),
              sseDoneBytes(),
            ]),
            200,
            headers: const <String, String>{
              'content-type': 'text/event-stream; charset=utf-8',
            },
          );
        }

        // Background memory extraction call (stream: false).
        if (!backgroundJobDone.isCompleted) {
          backgroundJobDone.complete();
        }
        final jsonReply = jsonEncode(<String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{
                'role': 'assistant',
                'content': 'FACTS:\n- User biasa ngopi malam sambil kerja.\nSUMMARY:\nDewanto ingin ngopi dan Rina langsung ingat kesukaannya.',
              },
            },
          ],
        });
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(jsonReply)),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      }),
    );

    final container = ProviderContainer(
      overrides: [
        characterRepositoryProvider.overrideWithValue(characterRepo),
        userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
        chatRepositoryProvider.overrideWithValue(chatRepo),
        memoryRepositoryProvider.overrideWithValue(memoryRepo),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        apiServiceProvider.overrideWithValue(apiService),
      ],
    );

    addTearDown(() {
      container.dispose();
      apiService.dispose();
      characterRepo.dispose();
      userProfileRepo.dispose();
      chatRepo.dispose();
      memoryRepo.dispose();
      settingsRepo.dispose();
    });

    final provider = chatControllerProvider(rina.id);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);

    final controller = container.read(provider.notifier);
    final sent = await controller.sendMessage('Lagi pengen ngopi nih');
    expect(sent, isTrue);

    // Wait for both main SSE response and background memory extraction to finish.
    await backgroundJobDone.future.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(recordedPayloads, hasLength(2));

    // 1. Verify main chat request used primary model, sliding window (8),
    //    and selectively injected ONLY the coffee fact (not cat/concert).
    final chatReq = recordedPayloads[0];
    expect(chatReq['model'], 'gpt-4o');
    expect(chatReq['stream'], isTrue);
    final chatMessages = (chatReq['messages'] as List)
        .cast<Map<String, dynamic>>();
    expect(chatMessages, hasLength(9)); // 1 system + 8 sliding window messages.
    final systemPrompt = chatMessages.first['content'] as String;
    expect(
      systemPrompt,
      contains('[Memory: User suka kopi pahit tanpa gula.]'),
    );
    expect(systemPrompt, isNot(contains('Mochi')));
    expect(systemPrompt, isNot(contains('konser')));

    // 2. Verify background extraction ran automatically on cheaper memoryModelId
    //    and persisted both the new fact and rolling summary.
    final bgReq = recordedPayloads[1];
    expect(bgReq['model'], 'gpt-4o-mini');
    expect(bgReq['stream'], isFalse);

    final factsAfter = await memoryRepo.getFacts(session.id);
    final summariesAfter = await memoryRepo.getSummaries(session.id);
    expect(
      factsAfter.any(
        (f) => f.content == 'User biasa ngopi malam sambil kerja.',
      ),
      isTrue,
    );
    expect(summariesAfter, hasLength(1));
    expect(
      (await memoryRepo.getMemoryState(session.id)).lastProcessedSequence,
      10,
    );
  });

  test('editing a previously memory-processed user message rolls back stale memory before regenerating and re-syncs memory with updated branch', () async {
    final rina = CharacterModel(
      id: 'char-rina-edit',
      name: 'Rina',
      personality: 'Hangat dan santai.',
      language: 'id',
      createdAt: fixedTime,
      updatedAt: fixedTime,
    );
    final profile = UserProfileModel(
      id: 1,
      name: 'Dewanto',
      updatedAt: fixedTime,
    );

    final characterRepo = FakeCharacterRepository(
      initialCharacters: <CharacterModel>[rina],
    );
    final userProfileRepo = FakeUserProfileRepository(initialProfile: profile);
    final chatRepo = FakeChatRepository();
    final memoryRepo = FakeMemoryRepository();
    final settingsRepo = FakeSettingsRepository(
      initialSettings: const RouterSettingsModel(
        baseUrl: AppConstants.defaultBaseUrl,
        apiKey: 'secret-key',
        modelId: 'gpt-4o',
        memoryModelId: 'gpt-4o-mini',
        appLanguage: 'id',
        tokenCompression: 'balanced',
        longTermMemoryEnabled: true,
      ),
    );

    final session = await chatRepo.getOrCreateChatForCharacter(
      rina,
      userProfile: profile,
    );

    // Populate 6 messages (seq 1..6), where seq 3 is the user message we will edit.
    await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.user,
      content: 'Halo Rina!',
    );
    await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.assistant,
      content: 'Halo Dewanto!',
    );
    final targetUserMsg = await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.user,
      content: 'Aku tinggal di Tokyo dan suka sushi.',
    );
    await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.assistant,
      content: 'Wah seru banget di Tokyo!',
    );
    await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.user,
      content: 'Iya, nanti kita jalan ke Shibuya.',
    );
    await chatRepo.addMessage(
      chatId: session.id,
      role: ChatRole.assistant,
      content: 'Siap, ayo ke Shibuya!',
    );

    // Commit memory for turns 1..6 (including stale Tokyo fact) + 1 manual fact.
    await memoryRepo.addManualFact(
      chatId: session.id,
      content: 'User suka kopi hitam.',
    );
    await memoryRepo.saveExtractionBatch(
      chatId: session.id,
      newFacts: const <String>['User tinggal di Tokyo dan suka sushi.'],
      rollingSummary:
          'Dewanto cerita ia tinggal di Tokyo dan ingin ke Shibuya.',
      startSequence: 1,
      endSequence: 6,
    );

    final recordedPayloads = <Map<String, dynamic>>[];
    final resyncDone = Completer<void>();

    final apiService = ApiService(
      clientFactory: () => FakeHttpClient((request) async {
        final body =
            jsonDecode((request as http.Request).body) as Map<String, dynamic>;
        recordedPayloads.add(body);

        if (body['stream'] == true) {
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(<List<int>>[
              sseDeltaBytes('Wah asyik banget tinggal di Bali!'),
              sseDoneBytes(),
            ]),
            200,
            headers: const <String, String>{
              'content-type': 'text/event-stream; charset=utf-8',
            },
          );
        }

        if (!resyncDone.isCompleted) {
          resyncDone.complete();
        }
        final jsonReply = jsonEncode(<String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{
                'role': 'assistant',
                'content': 'FACTS:\n- User tinggal di Bali dan suka kopi.\nSUMMARY:\nDewanto bercerita bahwa ia tinggal di Bali.',
              },
            },
          ],
        });
        return http.StreamedResponse(
          Stream<List<int>>.value(utf8.encode(jsonReply)),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      }),
    );

    final container = ProviderContainer(
      overrides: [
        characterRepositoryProvider.overrideWithValue(characterRepo),
        userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
        chatRepositoryProvider.overrideWithValue(chatRepo),
        memoryRepositoryProvider.overrideWithValue(memoryRepo),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        apiServiceProvider.overrideWithValue(apiService),
      ],
    );

    addTearDown(() {
      container.dispose();
      apiService.dispose();
      characterRepo.dispose();
      userProfileRepo.dispose();
      chatRepo.dispose();
      memoryRepo.dispose();
      settingsRepo.dispose();
    });

    final provider = chatControllerProvider(rina.id);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);

    final controller = container.read(provider.notifier);
    final updated = await controller.editUserMessageAndRegenerate(
      messageId: targetUserMsg.id,
      newContent: 'Aku tinggal di Bali dan suka kopi hitam.',
    );
    expect(updated, isTrue);

    await resyncDone.future.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // 1. Verify regenerated chat payload did NOT contain stale Tokyo/Shibuya memory or truncated turns.
    expect(recordedPayloads, hasLength(2));
    final chatReq = recordedPayloads[0];
    final chatMessages = (chatReq['messages'] as List)
        .cast<Map<String, dynamic>>();
    final systemPrompt = chatMessages.first['content'] as String;
    expect(systemPrompt, isNot(contains('Tokyo')));
    expect(systemPrompt, isNot(contains('Shibuya')));
    expect(systemPrompt, contains('[Memory: User suka kopi hitam.]'));
    expect(
      chatMessages.map((m) => m['content']).toList(),
      contains('Aku tinggal di Bali dan suka kopi hitam.'),
    );
    expect(
      chatMessages.any((m) => (m['content'] as String).contains('Shibuya')),
      isFalse,
    );

    // 2. Verify persisted messages were truncated and contain the regenerated reply.
    final finalMessages = await chatRepo.getMessages(session.id);
    expect(finalMessages, hasLength(4));
    expect(finalMessages[2].id, targetUserMsg.id);
    expect(
      finalMessages[2].content,
      'Aku tinggal di Bali dan suka kopi hitam.',
    );
    expect(finalMessages[3].role, ChatRole.assistant);
    expect(finalMessages[3].content, 'Wah asyik banget tinggal di Bali!');

    // 3. Verify background memory re-synced with the new Bali branch and removed Tokyo.
    final factsAfter = await memoryRepo.getFacts(session.id);
    expect(factsAfter.any((f) => f.content.contains('Tokyo')), isFalse);
    expect(
      factsAfter.any((f) => f.content == 'User tinggal di Bali dan suka kopi.'),
      isTrue,
    );
    expect(factsAfter.any((f) => f.content == 'User suka kopi hitam.'), isTrue);
    final summariesAfter = await memoryRepo.getSummaries(session.id);
    expect(summariesAfter, hasLength(1));
    expect(summariesAfter.single.summary, contains('Bali'));
    expect(
      (await memoryRepo.getMemoryState(session.id)).lastProcessedSequence,
      4,
    );
  });
}
