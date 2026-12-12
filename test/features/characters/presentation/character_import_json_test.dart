import 'dart:convert';
import 'dart:typed_data';

import 'package:char_ai/core/providers/core_providers.dart';
import 'package:char_ai/core/theme/brutal_theme.dart';
import 'package:char_ai/features/characters/data/character_json_file_service.dart';
import 'package:char_ai/features/characters/domain/character_json_schema.dart';
import 'package:char_ai/features/characters/presentation/screens/character_list_screen.dart';
import 'package:char_ai/features/settings/domain/router_settings_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/fake_repositories.dart';

void main() {
  PickedJsonFile jsonFile(String fileName, String content) {
    return PickedJsonFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
    );
  }

  Widget buildHome({
    required FakeCharacterRepository characterRepo,
    required FakeSettingsRepository settingsRepo,
    required FakeCharacterJsonFileService fileService,
    Brightness brightness = Brightness.light,
  }) {
    return ProviderScope(
      overrides: [
        characterRepositoryProvider.overrideWithValue(characterRepo),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        characterJsonFileServiceProvider.overrideWithValue(fileService),
      ],
      child: MaterialApp(
        theme: BrutalTheme.build(brightness),
        home: const CharacterListScreen(),
      ),
    );
  }

  group('Character JSON Import on Home Screen', () {
    testWidgets(
      'positions Import JSON button directly above the New Character FAB',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(apiKey: 'test-key'),
        );
        final fileService = FakeCharacterJsonFileService();
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
          ),
        );
        await tester.pumpAndSettle();

        final importButtonFinder = find.byKey(
          const Key('import_character_json_button'),
        );
        final createFabFinder = find.byKey(const Key('create_character_fab'));

        expect(importButtonFinder, findsOneWidget);
        expect(createFabFinder, findsOneWidget);

        final importRect = tester.getRect(importButtonFinder);
        final createRect = tester.getRect(createFabFinder);

        expect(importRect.bottom, lessThanOrEqualTo(createRect.top));
        expect(
          (importRect.right - createRect.right).abs(),
          lessThanOrEqualTo(4),
        );
      },
    );

    testWidgets(
      'imports valid JSON character and immediately updates Home Screen list without refresh',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(apiKey: 'test-key'),
        );
        final fileService = FakeCharacterJsonFileService(
          nextPickedFile: jsonFile(
            'lyra.json',
            jsonEncode(<String, String>{
              'name': 'Lyra Chen',
              'language': 'en',
              'description': 'Deep-sea cartographer.',
              'personality': 'Analytical, patient, adventurous.',
              'scenario': 'Inside a research bathysphere with {{user}}.',
              'speakingStyle': 'Crisp and encouraging.',
              'firstMessage': 'Depth check complete, {{user}}.',
              'exampleDialogue': '{{user}}: Ready?\n{{char}}: Dive lights on.',
            }),
          ),
        );
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No characters yet'), findsOneWidget);

        // Open modal via Import JSON button.
        await tester.tap(find.byKey(const Key('import_character_json_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('import_json_dialog')), findsOneWidget);
        expect(find.text('Choose .json file'), findsOneWidget);

        // Tapping Import before picking a file does nothing.
        await tester.tap(find.byKey(const Key('import_json_confirm_button')));
        await tester.pump();
        expect(characterRepo.createdCharacters, isEmpty);

        // Pick JSON file and confirm import.
        await tester.tap(
          find.byKey(const Key('import_json_file_picker_input')),
        );
        await tester.pumpAndSettle();

        expect(fileService.pickCallCount, 1);
        expect(find.text('lyra.json'), findsOneWidget);

        await tester.tap(find.byKey(const Key('import_json_confirm_button')));
        await tester.pumpAndSettle();

        // Modal closes, character is saved with all fields, and Home Screen updates immediately.
        expect(find.byKey(const Key('import_json_dialog')), findsNothing);
        expect(characterRepo.createdCharacters, hasLength(1));

        final saved = characterRepo.createdCharacters.single;
        expect(saved.name, 'Lyra Chen');
        expect(saved.language, 'en');
        expect(saved.description, 'Deep-sea cartographer.');
        expect(saved.personality, 'Analytical, patient, adventurous.');
        expect(saved.scenario, 'Inside a research bathysphere with {{user}}.');
        expect(saved.speakingStyle, 'Crisp and encouraging.');
        expect(saved.firstMessage, 'Depth check complete, {{user}}.');
        expect(
          saved.exampleDialogue,
          '{{user}}: Ready?\n{{char}}: Dive lights on.',
        );

        expect(find.text('Lyra Chen'), findsOneWidget);
        expect(find.text('Deep-sea cartographer.'), findsOneWidget);
        expect(find.text('"Lyra Chen" imported.'), findsOneWidget);
      },
    );

    testWidgets(
      'downloads valid character_template.json to Downloads and shows confirmation',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(apiKey: 'test-key'),
        );
        final fileService = FakeCharacterJsonFileService();
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import_character_json_button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('import_json_download_template_button')),
        );
        await tester.pumpAndSettle();

        expect(fileService.savedTemplates, hasLength(1));
        final saved = fileService.savedTemplates.single;
        expect(saved.fileName, CharacterJsonValidator.templateFileName);

        // Generated template bytes must satisfy strict validation.
        final parsed = const CharacterJsonValidator().decodeBytesAndParse(
          fileName: saved.fileName,
          bytes: saved.bytes,
        );
        expect(parsed.name, isNotEmpty);

        expect(
          find.byKey(const Key('import_json_template_saved_banner')),
          findsOneWidget,
        );
        expect(
          find.text('Saved to Downloads/character_template.json'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows clear permission error without crashing when Downloads permission is denied',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(apiKey: 'test-key'),
        );
        final fileService = FakeCharacterJsonFileService(
          saveError: const CharacterFileTransferException(
            code: CharacterFileErrorCode.permissionDenied,
            message: 'Permission denied',
          ),
        );
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import_character_json_button')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('import_json_download_template_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('import_json_error_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Storage permission denied. Allow access to save to Downloads.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'aborts import and shows user-friendly error for missing required fields, unknown keys, malformed JSON, and non-json files',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(apiKey: 'test-key'),
        );
        final fileService = FakeCharacterJsonFileService();
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
            brightness: Brightness.dark,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('import_character_json_button')));
        await tester.pumpAndSettle();

        final errorCases = <({PickedJsonFile file, String expectedError})>[
          (
            file: jsonFile('broken.json', '{"name": "Aria",'),
            expectedError:
                'Invalid JSON format. Check brackets, quotes, and commas.',
          ),
          (
            file: jsonFile('missing_name.json', '{"description": "Hello"}'),
            expectedError: 'Missing required field: name.',
          ),
          (
            file: jsonFile(
              'extra_key.json',
              '{"name": "Aria", "unknownField": "nope"}',
            ),
            expectedError: 'Unsupported field: unknownField.',
          ),
          (
            file: jsonFile(
              'bad_lang.json',
              '{"name": "Aria", "language": "fr"}',
            ),
            expectedError: 'Invalid language "fr". Use auto, en, or id.',
          ),
          (
            file: jsonFile('notes.txt', '{"name": "Aria"}'),
            expectedError: 'Please select a .json file.',
          ),
        ];

        for (final errorCase in errorCases) {
          fileService.nextPickedFile = errorCase.file;
          await tester.tap(
            find.byKey(const Key('import_json_file_picker_input')),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('import_json_confirm_button')));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('import_json_dialog')), findsOneWidget);
          expect(
            find.byKey(const Key('import_json_error_banner')),
            findsOneWidget,
          );
          expect(find.text(errorCase.expectedError), findsOneWidget);
          expect(characterRepo.createdCharacters, isEmpty);
        }
      },
    );

    testWidgets(
      'renders localized Bahasa Indonesia labels and errors cleanly',
      (WidgetTester tester) async {
        final characterRepo = FakeCharacterRepository();
        final settingsRepo = FakeSettingsRepository(
          initialSettings: const RouterSettingsModel(
            apiKey: 'test-key',
            appLanguage: 'id',
          ),
        );
        final fileService = FakeCharacterJsonFileService(
          nextPickedFile: jsonFile(
            'bad.json',
            '{"name": "Rina", "extra": "x"}',
          ),
        );
        addTearDown(() {
          characterRepo.dispose();
          settingsRepo.dispose();
        });

        await tester.pumpWidget(
          buildHome(
            characterRepo: characterRepo,
            settingsRepo: settingsRepo,
            fileService: fileService,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Impor JSON'), findsOneWidget);
        await tester.tap(find.byKey(const Key('import_character_json_button')));
        await tester.pumpAndSettle();

        expect(find.text('Impor Karakter'), findsOneWidget);
        expect(find.text('Pilih file .json'), findsOneWidget);
        expect(find.text('Unduh Template'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('import_json_file_picker_input')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('import_json_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.text('Field tidak didukung: extra.'), findsOneWidget);
        expect(characterRepo.createdCharacters, isEmpty);
      },
    );
  });
}
