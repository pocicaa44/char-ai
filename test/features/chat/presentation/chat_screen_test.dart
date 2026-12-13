import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/api_service.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/chat/presentation/screens/chat_screen.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_http_client.dart';
import '../../../helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 10, 12, 0);

  CharacterModel makeAria() {
    return CharacterModel(
      id: 'char-aria',
      name: 'Aria',
      description: 'Orbital archivist.',
      personality: 'Warm and analytical.',
      firstMessage: 'Hello {{user}}, I am {{char}}!',
      createdAt: fixedTime,
      updatedAt: fixedTime,
    );
  }

  UserProfileModel makeUserProfile() {
    return UserProfileModel(
      id: 1,
      name: 'Dewanto',
      personaContext: 'Starship engineer.',
      updatedAt: fixedTime,
    );
  }

  const configuredSettings = RouterSettingsModel(
    baseUrl: AppConstants.defaultBaseUrl,
    apiKey: 'test-9router-key',
    modelId: AppConstants.defaultModelId,
  );

  group('ChatScreen', () {
    testWidgets(
      'renders initial formatted greeting and persisted messages without crashing',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((_) async {
            fail('No network call expected on initial render');
          }),
        );

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Aria'), findsWidgets);
        expect(find.text('Hello Dewanto, I am Aria!'), findsOneWidget);
        expect(find.byKey(const Key('chat_input_field')), findsOneWidget);
        expect(find.byKey(const Key('chat_send_button')), findsOneWidget);
        expect(find.byKey(const Key('chat_error_banner')), findsNothing);

        // Add persisted user and assistant turns and confirm reactive rendering.
        final session = await chatRepo.getChatForCharacter(aria.id);
        expect(session, isNotNull);
        final userMsg = await chatRepo.addMessage(
          chatId: session!.id,
          role: ChatRole.user,
          content: 'Good morning, Aria.',
        );
        final assistantMsg = await chatRepo.addMessage(
          chatId: session.id,
          role: ChatRole.assistant,
          content: 'Good morning, Dewanto! Ready for launch?',
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey<String>('msg_${userMsg.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey<String>('msg_${assistantMsg.id}')),
          findsOneWidget,
        );
        expect(find.text('Good morning, Aria.'), findsOneWidget);
        expect(
          find.text('Good morning, Dewanto! Ready for launch?'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'streams SSE chunks incrementally and transitions cleanly to persisted assistant message',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        late FakeHttpClient scopedClient;
        final bodyController = StreamController<List<int>>();
        final apiService = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                bodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream; charset=utf-8',
                },
              );
            });
            return scopedClient;
          },
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Tell me a starship story.',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // User message persisted, draft cleared, and awaiting-first-token UI shown.
        expect(find.text('Tell me a starship story.'), findsOneWidget);
        final inputField = tester.widget<TextField>(
          find.byKey(const Key('chat_input_field')),
        );
        expect(inputField.controller?.text, isEmpty);
        expect(find.byKey(const Key('chat_streaming_bubble')), findsOneWidget);
        expect(find.byKey(const Key('chat_stop_button')), findsOneWidget);
        expect(find.text('Thinking...'), findsOneWidget);

        // Emit first SSE chunk.
        bodyController.add(sseDeltaBytes('Beyond the nebula, '));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Typing...'), findsOneWidget);
        expect(find.textContaining('Beyond the nebula,'), findsOneWidget);

        // Emit second SSE chunk.
        bodyController.add(sseDeltaBytes('a silver beacon pulsed.'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.textContaining('Beyond the nebula, a silver beacon pulsed.'),
          findsOneWidget,
        );

        // Finish stream with [DONE] and close body.
        bodyController.add(sseDoneBytes());
        await tester.pump();
        await tester.runAsync(() async {
          await Future<void>.delayed(Duration.zero);
          await bodyController.close();
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();

        // Streaming bubble disappears, send button returns, and message is persisted.
        expect(find.byKey(const Key('chat_streaming_bubble')), findsNothing);
        expect(find.byKey(const Key('chat_send_button')), findsOneWidget);
        expect(
          find.text('Beyond the nebula, a silver beacon pulsed.'),
          findsOneWidget,
        );
        expect(scopedClient.isClosed, isTrue);

        final session = await chatRepo.getChatForCharacter(aria.id);
        final persisted = await chatRepo.getMessages(session!.id);
        expect(persisted, hasLength(3));
        expect(persisted.last.role, ChatRole.assistant);
        expect(
          persisted.last.content,
          'Beyond the nebula, a silver beacon pulsed.',
        );
      },
    );

    testWidgets(
      'shows error banner with Open Settings button and preserves draft when API key is missing',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(
            baseUrl: AppConstants.defaultBaseUrl,
            apiKey: '',
            modelId: AppConstants.defaultModelId,
          ),
        );
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((_) async {
            fail('API should not be called when API Key is missing');
          }),
        );

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Unsent message draft',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chat_error_banner')), findsOneWidget);
        expect(
          find.byKey(const Key('chat_open_settings_button')),
          findsOneWidget,
        );

        // User input text is preserved so nothing is lost.
        final inputField = tester.widget<TextField>(
          find.byKey(const Key('chat_input_field')),
        );
        expect(inputField.controller?.text, 'Unsent message draft');

        // Only the initial greeting exists; no user turn was written.
        final session = await chatRepo.getChatForCharacter(aria.id);
        final messages = await chatRepo.getMessages(session!.id);
        expect(messages, hasLength(1));
        expect(messages.single.role, ChatRole.assistant);
      },
    );

    testWidgets(
      'Reset Chat menu opens confirmation dialog and resets conversation to initial greeting',
      (WidgetTester tester) async {
        final aria = makeAria();
        final session = ChatSession(
          id: 'chat-existing',
          characterId: aria.id,
          title: aria.name,
          createdAt: fixedTime,
          updatedAt: fixedTime,
        );
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository(
          initialSessions: <String, ChatSession>{aria.id: session},
          initialMessages: <String, List<ChatMessageModel>>{
            session.id: <ChatMessageModel>[
              ChatMessageModel(
                id: 'm1',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Hello Dewanto, I am Aria!',
                createdAt: fixedTime,
                sequence: 1,
              ),
              ChatMessageModel(
                id: 'm2',
                chatId: session.id,
                role: ChatRole.user,
                content: 'Old message to be wiped',
                createdAt: fixedTime.add(const Duration(seconds: 5)),
                sequence: 2,
              ),
              ChatMessageModel(
                id: 'm3',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Old assistant reply',
                createdAt: fixedTime.add(const Duration(seconds: 10)),
                sequence: 3,
              ),
            ],
          },
        );
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );
        final apiService = ApiService();

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Old message to be wiped'), findsOneWidget);
        expect(find.text('Old assistant reply'), findsOneWidget);

        await tester.tap(find.byKey(const Key('chat_menu_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('chat_menu_reset_chat')));
        await tester.pumpAndSettle();

        expect(find.text('Reset Chat?'), findsOneWidget);
        expect(
          find.byKey(const Key('confirm_reset_chat_button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('confirm_reset_chat_button')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(chatRepo.resetCallCount, 1);
        expect(find.text('Old message to be wiped'), findsNothing);
        expect(find.text('Old assistant reply'), findsNothing);
        expect(find.text('Hello Dewanto, I am Aria!'), findsOneWidget);
      },
    );

    testWidgets(
      'stopping stream mid-generation persists partial assistant text cleanly',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        late FakeHttpClient scopedClient;
        final bodyController = StreamController<List<int>>();
        final apiService = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                bodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            });
            return scopedClient;
          },
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Start counting',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        bodyController.add(sseDeltaBytes('One, two, three'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.textContaining('One, two, three'), findsOneWidget);

        await tester.tap(find.byKey(const Key('chat_stop_button')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(scopedClient.isClosed, isTrue);
        expect(find.byKey(const Key('chat_streaming_bubble')), findsNothing);
        expect(find.byKey(const Key('chat_send_button')), findsOneWidget);
        expect(find.text('One, two, three'), findsOneWidget);

        final session = await chatRepo.getChatForCharacter(aria.id);
        final messages = await chatRepo.getMessages(session!.id);
        expect(messages.last.role, ChatRole.assistant);
        expect(messages.last.content, 'One, two, three');
      },
    );

    testWidgets(
      'disposing ChatScreen mid-stream cancels active stream cleanly with no uncaught errors or pending timers',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        late FakeHttpClient scopedClient;
        var upstreamCancelled = false;
        final bodyController = StreamController<List<int>>(
          onCancel: () {
            upstreamCancelled = true;
          },
        );

        final apiService = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                bodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            });
            return scopedClient;
          },
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      key: const Key('open_chat_button'),
                      onPressed: () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => ChatScreen(characterId: aria.id),
                          ),
                        );
                      },
                      child: const Text('Open Chat'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_chat_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Stream a long reply',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Emit one chunk while leaving the SSE stream actively open.
        bodyController.add(sseDeltaBytes('Still streaming...'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));

        expect(find.byKey(const Key('chat_streaming_bubble')), findsOneWidget);
        expect(find.textContaining('Still streaming...'), findsOneWidget);
        expect(upstreamCancelled, isFalse);
        expect(scopedClient.isClosed, isFalse);

        // Navigate back mid-stream to unmount ChatScreen and auto-dispose ChatController.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('open_chat_button')), findsOneWidget);
        expect(upstreamCancelled, isTrue);
        expect(scopedClient.isClosed, isTrue);
        expect(scopedClient.closeCount, 1);

        // Closing the stream after disposal produces zero uncaught exceptions.
        await tester.runAsync(bodyController.close);
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'deleting character while streaming cancels active stream cleanly and shows unavailable state',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        late FakeHttpClient scopedClient;
        var upstreamCancelled = false;
        final bodyController = StreamController<List<int>>(
          onCancel: () {
            upstreamCancelled = true;
          },
        );
        final apiService = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                bodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            });
            return scopedClient;
          },
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Are you still there?',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        bodyController.add(sseDeltaBytes('Yes, I am'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('chat_streaming_bubble')), findsOneWidget);

        // Delete character while stream is open.
        await characterRepo.deleteCharacter(aria.id);
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(upstreamCancelled, isTrue);
        expect(scopedClient.isClosed, isTrue);
        expect(find.text('Character is no longer available.'), findsOneWidget);
        expect(find.byKey(const Key('chat_streaming_bubble')), findsNothing);
      },
    );

    testWidgets(
      'Retry after pre-token failure and mid-stream failure never duplicates user message',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        var attempt = 0;
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((request) async {
            attempt++;
            if (attempt == 1) {
              // Attempt 1: fails before first token (HTTP 500).
              return http.StreamedResponse(
                Stream<List<int>>.value(
                  '{"error":{"message":"Upstream server error"}}'.codeUnits,
                ),
                500,
              );
            }
            if (attempt == 2) {
              // Attempt 2: fails mid-stream after emitting partial text.
              final controller = StreamController<List<int>>();
              Future<void>.microtask(() async {
                controller.add(sseDeltaBytes('Partial broken '));
                controller.addError(StateError('connection dropped'));
                await controller.close();
              });
              return http.StreamedResponse(
                controller.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            }
            // Attempt 3: succeeds cleanly.
            return http.StreamedResponse(
              Stream<List<int>>.fromIterable(<List<int>>[
                sseDeltaBytes('Recovered full answer.'),
                sseDoneBytes(),
              ]),
              200,
              headers: const <String, String>{
                'content-type': 'text/event-stream',
              },
            );
          }),
        );

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        // Send once -> attempt 1 fails with HTTP 500.
        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Run diagnostics',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chat_error_banner')), findsOneWidget);
        expect(find.text('Upstream server error'), findsOneWidget);

        // Retry -> attempt 2 emits partial text then errors mid-stream.
        await tester.tap(find.byKey(const Key('chat_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chat_error_banner')), findsOneWidget);
        expect(find.text('Partial broken'), findsOneWidget);

        // Retry again -> attempt 3 replaces partial reply with clean full reply.
        await tester.tap(find.byKey(const Key('chat_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chat_error_banner')), findsNothing);
        expect(find.text('Partial broken'), findsNothing);
        expect(find.text('Recovered full answer.'), findsOneWidget);

        final session = await chatRepo.getChatForCharacter(aria.id);
        final persisted = await chatRepo.getMessages(session!.id);
        final userMessages = persisted.where((m) => m.isUser).toList();
        expect(userMessages, hasLength(1));
        expect(userMessages.single.content, 'Run diagnostics');
        expect(persisted.last.role, ChatRole.assistant);
        expect(persisted.last.content, 'Recovered full answer.');
      },
    );

    testWidgets(
      'Reset Chat while actively streaming cancels stream and persists no leftover chunks',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );

        late FakeHttpClient scopedClient;
        var upstreamCancelled = false;
        final bodyController = StreamController<List<int>>(
          onCancel: () {
            upstreamCancelled = true;
          },
        );
        final apiService = ApiService(
          clientFactory: () {
            scopedClient = FakeHttpClient((request) async {
              return http.StreamedResponse(
                bodyController.stream,
                200,
                headers: const <String, String>{
                  'content-type': 'text/event-stream',
                },
              );
            });
            return scopedClient;
          },
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Start a long story',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        bodyController.add(sseDeltaBytes('Chapter one...'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('chat_streaming_bubble')), findsOneWidget);

        // Open menu -> Reset Chat -> Confirm while streaming.
        await tester.tap(find.byKey(const Key('chat_menu_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const Key('chat_menu_reset_chat')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const Key('confirm_reset_chat_button')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(upstreamCancelled, isTrue);
        expect(scopedClient.isClosed, isTrue);
        expect(find.byKey(const Key('chat_streaming_bubble')), findsNothing);
        expect(find.text('Chapter one...'), findsNothing);
        expect(find.text('Start a long story'), findsNothing);
        expect(find.text('Hello Dewanto, I am Aria!'), findsOneWidget);

        final session = await chatRepo.getChatForCharacter(aria.id);
        final persisted = await chatRepo.getMessages(session!.id);
        expect(persisted, hasLength(1));
        expect(persisted.single.role, ChatRole.assistant);
        expect(persisted.single.content, 'Hello Dewanto, I am Aria!');
      },
    );

    testWidgets(
      'long-pressing a user message edits it, truncates subsequent messages, and regenerates AI response; assistant messages cannot be edited',
      (WidgetTester tester) async {
        final aria = makeAria();
        final session = ChatSession(
          id: 'chat-edit-flow',
          characterId: aria.id,
          title: aria.name,
          createdAt: fixedTime,
          updatedAt: fixedTime,
        );
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository(
          initialSessions: <String, ChatSession>{aria.id: session},
          initialMessages: <String, List<ChatMessageModel>>{
            session.id: <ChatMessageModel>[
              ChatMessageModel(
                id: 'm1',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Hello Dewanto, I am Aria!',
                createdAt: fixedTime,
                sequence: 1,
              ),
              ChatMessageModel(
                id: 'm2',
                chatId: session.id,
                role: ChatRole.user,
                content: 'Original question about Mars',
                createdAt: fixedTime.add(const Duration(seconds: 5)),
                sequence: 2,
              ),
              ChatMessageModel(
                id: 'm3',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Mars is the red planet.',
                createdAt: fixedTime.add(const Duration(seconds: 10)),
                sequence: 3,
              ),
              ChatMessageModel(
                id: 'm4',
                chatId: session.id,
                role: ChatRole.user,
                content: 'Follow-up about Martian moons',
                createdAt: fixedTime.add(const Duration(seconds: 15)),
                sequence: 4,
              ),
              ChatMessageModel(
                id: 'm5',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Phobos and Deimos orbit Mars.',
                createdAt: fixedTime.add(const Duration(seconds: 20)),
                sequence: 5,
              ),
            ],
          },
        );
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );
        final recordedBodies = <Map<String, dynamic>>[];
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((request) async {
            final body = jsonDecode(
              (request as http.Request).body,
            ) as Map<String, dynamic>;
            recordedBodies.add(body);
            return http.StreamedResponse(
              Stream<List<int>>.fromIterable(<List<int>>[
                sseDeltaBytes('Europa has a vast subsurface ocean.'),
                sseDoneBytes(),
              ]),
              200,
              headers: const <String, String>{
                'content-type': 'text/event-stream; charset=utf-8',
              },
            );
          }),
        );

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Long-pressing an assistant message must NOT open the edit dialog.
        await tester.longPress(find.text('Mars is the red planet.'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('edit_message_dialog')), findsNothing);

        // 2. Long-pressing a user message opens the pre-filled edit dialog.
        await tester.longPress(find.text('Original question about Mars'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('edit_message_dialog')), findsOneWidget);

        final editField = tester.widget<TextField>(
          find.byKey(const Key('edit_message_text_field')),
        );
        expect(editField.controller?.text, 'Original question about Mars');

        // 3. Save is disabled when text is unchanged or blank.
        await tester.tap(find.byKey(const Key('edit_message_save_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('edit_message_dialog')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('edit_message_text_field')),
          '   ',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('edit_message_save_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('edit_message_dialog')), findsOneWidget);

        // 4. Enter updated text and save -> truncates m3..m5 and streams new reply.
        await tester.enterText(
          find.byKey(const Key('edit_message_text_field')),
          'Tell me about Europa instead',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('edit_message_save_button')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('edit_message_dialog')), findsNothing);
        expect(find.text('Tell me about Europa instead'), findsOneWidget);
        expect(
          find.text('Europa has a vast subsurface ocean.'),
          findsOneWidget,
        );
        expect(find.text('Original question about Mars'), findsNothing);
        expect(find.text('Mars is the red planet.'), findsNothing);
        expect(find.text('Follow-up about Martian moons'), findsNothing);
        expect(find.text('Phobos and Deimos orbit Mars.'), findsNothing);

        // Verify persisted timeline and API payload context.
        final persisted = await chatRepo.getMessages(session.id);
        expect(persisted, hasLength(3));
        expect(persisted[0].id, 'm1');
        expect(persisted[1].id, 'm2');
        expect(persisted[1].content, 'Tell me about Europa instead');
        expect(persisted[2].role, ChatRole.assistant);
        expect(persisted[2].content, 'Europa has a vast subsurface ocean.');

        expect(recordedBodies, hasLength(1));
        final sentMessages = (recordedBodies.single['messages'] as List)
            .cast<Map<String, dynamic>>();
        expect(sentMessages.last['content'], 'Tell me about Europa instead');
        expect(
          sentMessages.any((m) => (m['content'] as String).contains('Phobos')),
          isFalse,
        );
      },
    );

    testWidgets(
      'long-pressing a user message is blocked while AI response is streaming',
      (WidgetTester tester) async {
        final aria = makeAria();
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: configuredSettings,
        );
        final bodyController = StreamController<List<int>>();
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((request) async {
            return http.StreamedResponse(
              bodyController.stream,
              200,
              headers: const <String, String>{
                'content-type': 'text/event-stream',
              },
            );
          }),
        );

        addTearDown(() async {
          if (!bodyController.isClosed) {
            await bodyController.close();
          }
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('chat_input_field')),
          'Streaming test prompt',
        );
        await tester.tap(find.byKey(const Key('chat_send_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byKey(const Key('chat_streaming_bubble')), findsOneWidget);

        await tester.longPress(find.text('Streaming test prompt'));
        await tester.pump();
        expect(find.byKey(const Key('edit_message_dialog')), findsNothing);
      },
    );

    testWidgets(
      'editing a user message with missing API key preserves history without truncating',
      (WidgetTester tester) async {
        final aria = makeAria();
        final session = ChatSession(
          id: 'chat-edit-unconfigured',
          characterId: aria.id,
          title: aria.name,
          createdAt: fixedTime,
          updatedAt: fixedTime,
        );
        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final userProfileRepo = FakeUserProfileRepository(
          initialProfile: makeUserProfile(),
        );
        final chatRepo = FakeChatRepository(
          initialSessions: <String, ChatSession>{aria.id: session},
          initialMessages: <String, List<ChatMessageModel>>{
            session.id: <ChatMessageModel>[
              ChatMessageModel(
                id: 'm1',
                chatId: session.id,
                role: ChatRole.user,
                content: 'Keep this message safe',
                createdAt: fixedTime,
                sequence: 1,
              ),
              ChatMessageModel(
                id: 'm2',
                chatId: session.id,
                role: ChatRole.assistant,
                content: 'Keep this reply safe too',
                createdAt: fixedTime.add(const Duration(seconds: 5)),
                sequence: 2,
              ),
            ],
          },
        );
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(
            baseUrl: AppConstants.defaultBaseUrl,
            apiKey: '',
            modelId: AppConstants.defaultModelId,
          ),
        );
        final apiService = ApiService(
          clientFactory: () => FakeHttpClient((_) async {
            fail('API should not be called when API Key is missing');
          }),
        );

        addTearDown(() {
          apiService.dispose();
          characterRepo.dispose();
          userProfileRepo.dispose();
          chatRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
              chatRepositoryProvider.overrideWithValue(chatRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              memoryRepositoryProvider.overrideWithValue(
                FakeMemoryRepository(),
              ),
              apiServiceProvider.overrideWithValue(apiService),
            ],
            child: MaterialApp(home: ChatScreen(characterId: aria.id)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.longPress(find.text('Keep this message safe'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('edit_message_text_field')),
          'Attempted edit while unconfigured',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('edit_message_save_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chat_error_banner')), findsOneWidget);
        expect(
          find.byKey(const Key('chat_open_settings_button')),
          findsOneWidget,
        );

        final persisted = await chatRepo.getMessages(session.id);
        expect(persisted, hasLength(2));
        expect(persisted[0].content, 'Keep this message safe');
        expect(persisted[1].content, 'Keep this reply safe too');
      },
    );
  });
}
