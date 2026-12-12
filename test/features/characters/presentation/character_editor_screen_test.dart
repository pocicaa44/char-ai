import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/characters/presentation/screens/character_editor_screen.dart';
import 'package:char_ai/features/characters/presentation/screens/character_list_screen.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import '../../../helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 10, 12, 0);

  Finder editorScrollable() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  Future<void> scrollToAndEnterText(
    WidgetTester tester,
    Key fieldKey,
    String text, {
    double delta = 200,
  }) async {
    final finder = find.byKey(fieldKey);
    await tester.scrollUntilVisible(
      finder,
      delta,
      scrollable: editorScrollable(),
    );
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.enterText(finder, text);
    await tester.pump();
  }

  group('CharacterEditorScreen', () {
    testWidgets('create mode renders all fields cleanly without crashing', (
      WidgetTester tester,
    ) async {
      final characterRepo = FakeCharacterRepository();
      final settingsRepo = FakeSettingsRepository();
      final avatarService = FakeCharacterAvatarService();
      addTearDown(() {
        characterRepo.dispose();
        settingsRepo.dispose();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            characterRepositoryProvider.overrideWithValue(characterRepo),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            characterAvatarServiceProvider.overrideWithValue(avatarService),
          ],
          child: const MaterialApp(home: CharacterEditorScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create Character'), findsWidgets);
      expect(find.byKey(const Key('character_save_button')), findsOneWidget);
      expect(
        find.byKey(const Key('character_pick_photo_button')),
        findsOneWidget,
      );

      final expectedFieldKeys = <Key>[
        const Key('character_name_field'),
        const Key('character_language_field'),
        const Key('character_description_field'),
        const Key('character_personality_field'),
        const Key('character_scenario_field'),
        const Key('character_speaking_style_field'),
        const Key('character_first_message_field'),
        const Key('character_example_dialogue_field'),
      ];

      for (final key in expectedFieldKeys) {
        final finder = find.byKey(key);
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: editorScrollable(),
        );
        expect(finder, findsOneWidget);
      }
    });

    testWidgets(
      'empty or whitespace-only Name fails inline validation and does not call repository',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository();
        final avatarService = FakeCharacterAvatarService();
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              characterAvatarServiceProvider.overrideWithValue(avatarService),
            ],
            child: const MaterialApp(home: CharacterEditorScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Submit completely empty form.
        await tester.tap(find.byKey(const Key('character_save_button')));
        await tester.pump();

        expect(find.text('Character name is required.'), findsOneWidget);
        expect(characterRepo.createdCharacters, isEmpty);

        // Submit whitespace-only name.
        await tester.enterText(
          find.byKey(const Key('character_name_field')),
          '    ',
        );
        await tester.tap(find.byKey(const Key('character_save_button')));
        await tester.pump();

        expect(find.text('Character name is required.'), findsOneWidget);
        expect(characterRepo.createdCharacters, isEmpty);
      },
    );

    testWidgets(
      'valid submission calls createCharacter with all entered fields and pops',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository();
        final avatarService = FakeCharacterAvatarService(
          nextPickedPath: '/tmp/compressed_aria.jpg',
        );
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        bool? popResult;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              characterAvatarServiceProvider.overrideWithValue(avatarService),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      key: const Key('open_create_button'),
                      onPressed: () async {
                        popResult = await Navigator.of(context).push<bool?>(
                          MaterialPageRoute<bool?>(
                            builder: (_) => const CharacterEditorScreen(),
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_create_button')));
        await tester.pumpAndSettle();

        // Pick compressed profile photo via gallery option.
        await tester.tap(find.byKey(const Key('character_pick_photo_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('avatar_option_gallery')));
        await tester.pumpAndSettle();

        await scrollToAndEnterText(
          tester,
          const Key('character_name_field'),
          'Aria Vance',
        );

        // Select Bahasa Indonesia for the character.
        await tester.tap(find.byKey(const Key('character_language_field')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bahasa Indonesia').last);
        await tester.pumpAndSettle();
        await scrollToAndEnterText(
          tester,
          const Key('character_description_field'),
          'Orbital archivist and navigator.',
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_personality_field'),
          'Calm, curious, witty.',
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_scenario_field'),
          'Aboard Horizon Station with {{user}}.',
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_speaking_style_field'),
          'Warm and observant.',
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_first_message_field'),
          'Welcome aboard, {{user}}!',
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_example_dialogue_field'),
          '{{user}}: Status report?\n{{char}}: All systems nominal.',
        );

        await tester.tap(find.byKey(const Key('character_save_button')));
        await tester.pumpAndSettle();

        expect(popResult, isTrue);
        expect(characterRepo.createdCharacters, hasLength(1));

        final saved = characterRepo.createdCharacters.single;
        expect(saved.name, 'Aria Vance');
        expect(saved.avatarPath, '/tmp/compressed_aria.jpg');
        expect(saved.language, 'id');
        expect(saved.description, 'Orbital archivist and navigator.');
        expect(saved.personality, 'Calm, curious, witty.');
        expect(saved.scenario, 'Aboard Horizon Station with {{user}}.');
        expect(saved.speakingStyle, 'Warm and observant.');
        expect(saved.firstMessage, 'Welcome aboard, {{user}}!');
        expect(
          saved.exampleDialogue,
          '{{user}}: Status report?\n{{char}}: All systems nominal.',
        );
      },
    );

    testWidgets(
      'edit mode pre-populates existing CharacterModel fields and calls updateCharacter on save',
      (WidgetTester tester) async {
        final existing = CharacterModel(
          id: 'char-edit-1',
          name: 'Captain Orion',
          description: 'Seasoned explorer.',
          personality: 'Brave and stoic.',
          scenario: 'Deep space freighter.',
          speakingStyle: 'Clipped naval phrasing.',
          firstMessage: 'Report to the bridge, {{user}}.',
          exampleDialogue: '{{user}}: Ready?\n{{char}}: Always.',
          createdAt: fixedTime,
          updatedAt: fixedTime,
        );

        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[existing],
        );
        final settingsRepo = FakeSettingsRepository();
        final avatarService = FakeCharacterAvatarService();
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        bool? popResult;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
              characterAvatarServiceProvider.overrideWithValue(avatarService),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: FilledButton(
                    key: const Key('open_edit_button'),
                    onPressed: () async {
                      popResult = await Navigator.of(context).push<bool?>(
                        MaterialPageRoute<bool?>(
                          builder: (_) =>
                              CharacterEditorScreen(character: existing),
                        ),
                      );
                    },
                    child: const Text('Edit'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_edit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Edit Character'), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);

        // Verify pre-populated values across fields.
        expect(find.text('Captain Orion'), findsWidgets);
        expect(find.text('Seasoned explorer.'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('character_personality_field')),
          200,
          scrollable: editorScrollable(),
        );
        expect(find.text('Brave and stoic.'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('character_scenario_field')),
          200,
          scrollable: editorScrollable(),
        );
        expect(find.text('Deep space freighter.'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('character_example_dialogue_field')),
          200,
          scrollable: editorScrollable(),
        );
        expect(
          find.text('{{user}}: Ready?\n{{char}}: Always.'),
          findsOneWidget,
        );

        await scrollToAndEnterText(
          tester,
          const Key('character_speaking_style_field'),
          'Direct and reassuring.',
          delta: -200,
        );
        await scrollToAndEnterText(
          tester,
          const Key('character_first_message_field'),
          'Good to have you on deck, {{user}}.',
          delta: 200,
        );

        // Scroll back to top and update Name.
        await scrollToAndEnterText(
          tester,
          const Key('character_name_field'),
          'Admiral Orion',
          delta: -200,
        );

        await tester.tap(find.byKey(const Key('character_save_button')));
        await tester.pumpAndSettle();

        expect(popResult, isTrue);
        expect(characterRepo.createdCharacters, isEmpty);
        expect(characterRepo.updatedCharacters, hasLength(1));

        final updated = characterRepo.updatedCharacters.single;
        expect(updated.id, existing.id);
        expect(updated.createdAt, existing.createdAt);
        expect(updated.name, 'Admiral Orion');
        expect(updated.description, 'Seasoned explorer.');
        expect(updated.personality, 'Brave and stoic.');
        expect(updated.scenario, 'Deep space freighter.');
        expect(updated.speakingStyle, 'Direct and reassuring.');
        expect(updated.firstMessage, 'Good to have you on deck, {{user}}.');
        expect(updated.exampleDialogue, '{{user}}: Ready?\n{{char}}: Always.');
      },
    );
  });

  group('CharacterListScreen', () {
    testWidgets(
      'displays character cards, hides setup banner when configured, and confirms deletion',
      (WidgetTester tester) async {
        final aria = CharacterModel(
          id: 'char-aria',
          name: 'Aria',
          description: 'Orbital archivist with a dry sense of humor.',
          createdAt: fixedTime,
          updatedAt: fixedTime,
        );

        final characterRepo = FakeCharacterRepository(
          initialCharacters: <CharacterModel>[aria],
        );
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(
            apiKey: 'configured-test-key',
          ),
        );
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              characterRepositoryProvider.overrideWithValue(characterRepo),
              settingsRepositoryProvider.overrideWithValue(settingsRepo),
            ],
            child: const MaterialApp(home: CharacterListScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('api_setup_banner')), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('character_card_char-aria')),
          findsOneWidget,
        );
        expect(find.text('Aria'), findsOneWidget);
        expect(
          find.text('Orbital archivist with a dry sense of humor.'),
          findsOneWidget,
        );

        // Open card popup menu -> Delete -> Cancel first.
        await tester.tap(
          find.byKey(const ValueKey<String>('character_menu_char-aria')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Delete Character?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(characterRepo.deletedCharacterIds, isEmpty);

        // Open card popup menu -> Delete -> Confirm.
        await tester.tap(
          find.byKey(const ValueKey<String>('character_menu_char-aria')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('confirm_delete_character_button')),
        );
        await tester.pumpAndSettle();

        expect(characterRepo.deletedCharacterIds, <String>['char-aria']);
        expect(find.text('No characters yet'), findsOneWidget);
      },
    );
  });
}
