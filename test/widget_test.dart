import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:char_ai/app/app.dart';
import 'package:char_ai/core/constants/app_constants.dart';
import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/features/characters/domain/character_model.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';

import 'helpers/fake_repositories.dart';

void main() {
  final fixedTime = DateTime.utc(2026, 12, 10, 12, 0);

  testWidgets(
    'CharAiApp launches straight to CharacterListScreen empty state with zero login screen',
    (WidgetTester tester) async {
      final characterRepo = FakeCharacterRepository();
      final settingsRepo = FakeSettingsRepository(
        initialSettings: const RouterSettingsModel(),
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
          child: const CharAiApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('char ai'), findsOneWidget);
      expect(find.text('No characters yet'), findsOneWidget);
      expect(
        find.byKey(const Key('empty_create_character_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('api_setup_banner')), findsOneWidget);
      expect(find.textContaining('Login'), findsNothing);
      expect(find.textContaining('Sign in'), findsNothing);
    },
  );

  testWidgets(
    'CharAiApp renders character cards and navigates to SettingsScreen with defaults and API Key masking toggle',
    (WidgetTester tester) async {
      final characterRepo = FakeCharacterRepository(
        initialCharacters: <CharacterModel>[
          CharacterModel(
            id: 'char-1',
            name: 'Aria',
            description: 'Calm orbital archivist.',
            createdAt: fixedTime,
            updatedAt: fixedTime,
          ),
          CharacterModel(
            id: 'char-2',
            name: 'Kael',
            personality: 'Playful desert courier.',
            createdAt: fixedTime.subtract(const Duration(minutes: 5)),
            updatedAt: fixedTime.subtract(const Duration(minutes: 5)),
          ),
        ],
      );
      final settingsRepo = FakeSettingsRepository(
        initialSettings: const RouterSettingsModel(),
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
          child: const CharAiApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Character cards displayed cleanly on Home screen.
      expect(
        find.byKey(const ValueKey<String>('character_card_char-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('character_card_char-2')),
        findsOneWidget,
      );
      expect(find.text('Aria'), findsOneWidget);
      expect(find.text('Calm orbital archivist.'), findsOneWidget);
      expect(find.text('Kael'), findsOneWidget);
      expect(find.text('Playful desert courier.'), findsOneWidget);

      // Navigate to universal Settings screen.
      await tester.tap(find.byKey(const Key('nav_settings_button')));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.textContaining('9router'), findsNothing);

      final settingsScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;

      // Verify Theme mode selector (System | Light | Dark) switches live.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_theme_selector')),
        200,
        scrollable: settingsScrollable,
      );
      expect(find.byKey(const Key('settings_theme_selector')), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(settingsRepo.savedSettingsHistory.last.themeMode, 'dark');
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );

      // Verify AI Token Compression selector is present and switches live.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_token_compression_selector')),
        200,
        scrollable: settingsScrollable,
      );
      expect(
        find.byKey(const Key('settings_token_compression_selector')),
        findsOneWidget,
      );
      await tester.tap(find.text('Max'));
      await tester.pumpAndSettle();
      expect(
        settingsRepo.savedSettingsHistory.last.tokenCompression,
        'aggressive',
      );

      // Verify defaults for URL and Model.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_base_url_field')),
        200,
        scrollable: settingsScrollable,
      );
      final baseUrlEditable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const Key('settings_base_url_field')),
          matching: find.byType(EditableText),
        ),
      );
      expect(baseUrlEditable.controller.text, AppConstants.defaultBaseUrl);

      // Verify API Key field is masked by default and toggle works cleanly.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_api_key_field')),
        200,
        scrollable: settingsScrollable,
      );
      final apiKeyEditableFinder = find.descendant(
        of: find.byKey(const Key('settings_api_key_field')),
        matching: find.byType(EditableText),
      );
      expect(
        tester.widget<EditableText>(apiKeyEditableFinder).obscureText,
        isTrue,
      );
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('settings_api_key_field')),
        'my-secret-9router-token',
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const Key('settings_toggle_api_key_visibility')),
      );
      await tester.pump();
      expect(
        tester.widget<EditableText>(apiKeyEditableFinder).obscureText,
        isFalse,
      );
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('settings_toggle_api_key_visibility')),
      );
      await tester.pump();
      expect(
        tester.widget<EditableText>(apiKeyEditableFinder).obscureText,
        isTrue,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_model_id_field')),
        200,
        scrollable: settingsScrollable,
      );
      final modelIdEditable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const Key('settings_model_id_field')),
          matching: find.byType(EditableText),
        ),
      );
      expect(modelIdEditable.controller.text, AppConstants.defaultModelId);

      // Save settings and verify persistence via repository.
      await tester.tap(find.byKey(const Key('settings_save_button')));
      await tester.pumpAndSettle();

      expect(settingsRepo.savedSettingsHistory, hasLength(3));
      expect(
        settingsRepo.savedSettingsHistory.last.baseUrl,
        AppConstants.defaultBaseUrl,
      );
      expect(
        settingsRepo.savedSettingsHistory.last.modelId,
        AppConstants.defaultModelId,
      );
      expect(
        settingsRepo.savedSettingsHistory.last.apiKey,
        'my-secret-9router-token',
      );
      expect(find.text('Settings saved.'), findsOneWidget);

      // Switch language to Bahasa Indonesia and verify UI localizes live.
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings_language_selector')),
        -200,
        scrollable: settingsScrollable,
      );
      await tester.tap(find.text('Bahasa Indonesia'));
      await tester.pumpAndSettle();

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.textContaining('9router'), findsNothing);
      expect(settingsRepo.savedSettingsHistory.last.appLanguage, 'id');
    },
  );
}
