import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/core/theme/brutal_theme.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/chat/data/api_service.dart';
import 'package:char_ai/features/chat/domain/chat_models.dart';
import 'package:char_ai/features/memory/presentation/screens/memory_screen.dart';
import 'package:char_ai/features/profile/domain/user_profile_model.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_http_client.dart';
import '../../../helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 11, 12, 0);

  testWidgets(
    'MemoryScreen displays core memory, facts, supports manual add/delete, sync, and clear',
    (WidgetTester tester) async {
      final character = CharacterModel(
        id: 'char-aria',
        name: 'Aria',
        language: 'en',
        createdAt: fixedTime,
        updatedAt: fixedTime,
      );
      final profile = UserProfileModel(
        id: 1,
        name: 'Dewanto',
        updatedAt: fixedTime,
      );
      final characterRepo = FakeCharacterRepository(
        initialCharacters: <CharacterModel>[character],
      );
      final userProfileRepo = FakeUserProfileRepository(
        initialProfile: profile,
      );
      final chatRepo = FakeChatRepository();
      final memoryRepo = FakeMemoryRepository();
      final settingsRepo = FakeSettingsRepository(
        initialSettings: const RouterSettingsModel(
          baseUrl: AppConstants.defaultBaseUrl,
          apiKey: 'secret',
          modelId: AppConstants.defaultModelId,
          longTermMemoryEnabled: true,
        ),
      );

      final session = await chatRepo.getOrCreateChatForCharacter(character);
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.user,
        content: 'I love drinking black coffee.',
      );
      await chatRepo.addMessage(
        chatId: session.id,
        role: ChatRole.assistant,
        content: '*smiles* Noted, black coffee it is!',
      );

      final apiService = ApiService(
        clientFactory: () => FakeHttpClient((_) async {
          final body = jsonEncode(<String, dynamic>{
            'choices': <Map<String, dynamic>>[
              <String, dynamic>{
                'message': <String, dynamic>{
                  'role': 'assistant',
                  'content': 'FACTS:\n- User loves drinking black coffee.\nSUMMARY:\nUser told Aria about loving black coffee.',
                },
              },
            ],
          });
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode(body)),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        }),
      );

      addTearDown(() {
        apiService.dispose();
        characterRepo.dispose();
        userProfileRepo.dispose();
        chatRepo.dispose();
        memoryRepo.dispose();
        settingsRepo.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            characterRepositoryProvider.overrideWithValue(characterRepo),
            userProfileRepositoryProvider.overrideWithValue(userProfileRepo),
            chatRepositoryProvider.overrideWithValue(chatRepo),
            memoryRepositoryProvider.overrideWithValue(memoryRepo),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            apiServiceProvider.overrideWithValue(apiService),
          ],
          child: MaterialApp(
            theme: BrutalTheme.build(Brightness.light),
            home: MemoryScreen(
              characterId: character.id,
              chatId: session.id,
              characterName: character.name,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Memory · Aria'), findsOneWidget);
      expect(find.text('SQLite FTS5'), findsOneWidget);

      final listScrollable = find.byType(Scrollable).first;

      // Sync Memory Now triggers background extraction immediately.
      await tester.tap(find.byKey(const Key('memory_sync_now_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('User told Aria about loving black coffee.'),
        200,
        scrollable: listScrollable,
      );
      expect(
        find.text('User told Aria about loving black coffee.'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.text('User loves drinking black coffee.'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('User loves drinking black coffee.'), findsOneWidget);

      // Add a manual fact.
      final factField = find.byKey(const Key('memory_add_fact_field'));
      await tester.ensureVisible(factField);
      await tester.enterText(factField, 'User has a cat named Mochi.');
      await tester.tap(find.byKey(const Key('memory_add_fact_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('User has a cat named Mochi.'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('User has a cat named Mochi.'), findsOneWidget);

      // Delete the manual fact via its delete button.
      final mochiFact = (await memoryRepo.getFacts(session.id))
          .firstWhere((f) => f.content == 'User has a cat named Mochi.');
      final deleteBtn = find.byKey(
        ValueKey<String>('delete_fact_${mochiFact.id}'),
      );
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(find.text('User has a cat named Mochi.'), findsNothing);

      // Clear all remaining memory via confirmation dialog.
      await tester.tap(find.byKey(const Key('memory_clear_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_clear_memory_button')));
      await tester.pumpAndSettle();

      expect(await memoryRepo.getFacts(session.id), isEmpty);
      expect(await memoryRepo.getSummaries(session.id), isEmpty);
      expect(find.text('User loves drinking black coffee.'), findsNothing);
    },
  );
}
