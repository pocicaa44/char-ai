import 'dart:convert';
import 'dart:typed_data';

import 'package:char_ai/core/localization/app_language.dart';
import 'package:char_ai/features/characters/domain/character_json_schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = CharacterJsonValidator();

  group('CharacterJsonValidator.parseJsonString', () {
    test(
      'parses valid complete character JSON with all 8 supported fields',
      () {
        const rawJson = '''
      {
        "name": "  Aria Vance  ",
        "language": " ID ",
        "description": "Orbital archivist.",
        "personality": "Calm, witty.",
        "scenario": "Aboard Horizon Station with {{user}}.",
        "speakingStyle": "Warm and dryly humorous.",
        "firstMessage": "Welcome aboard, {{user}}.",
        "exampleDialogue": "{{user}}: Status?\\n{{char}}: Nominal."
      }
      ''';

        final payload = validator.parseJsonString(rawJson);

        expect(payload.name, 'Aria Vance');
        expect(payload.language, 'id');
        expect(payload.description, 'Orbital archivist.');
        expect(payload.personality, 'Calm, witty.');
        expect(payload.scenario, 'Aboard Horizon Station with {{user}}.');
        expect(payload.speakingStyle, 'Warm and dryly humorous.');
        expect(payload.firstMessage, 'Welcome aboard, {{user}}.');
        expect(
          payload.exampleDialogue,
          '{{user}}: Status?\n{{char}}: Nominal.',
        );
      },
    );

    test('parses valid minimal character JSON with only required name', () {
      final payload = validator.parseJsonString('{"name": "Kael"}');

      expect(payload.name, 'Kael');
      expect(payload.language, 'auto');
      expect(payload.description, '');
      expect(payload.personality, '');
      expect(payload.scenario, '');
      expect(payload.speakingStyle, '');
      expect(payload.firstMessage, '');
      expect(payload.exampleDialogue, '');
    });

    test('strips leading UTF-8 BOM cleanly', () {
      final payload = validator.parseJsonString('\uFEFF{"name": "Orion"}');

      expect(payload.name, 'Orion');
    });

    test('accepts case-insensitive supported language codes', () {
      expect(
        validator.parseJsonString('{"name": "A", "language": "AUTO"}').language,
        'auto',
      );
      expect(
        validator.parseJsonString('{"name": "A", "language": "En"}').language,
        'en',
      );
      expect(
        validator.parseJsonString('{"name": "A", "language": "ID"}').language,
        'id',
      );
    });

    test('rejects malformed JSON syntax', () {
      for (final broken in <String>[
        '{name: "Aria"}',
        '{"name": "Aria",}',
        '{"name": "Aria"',
        'not json at all',
      ]) {
        expect(
          () => validator.parseJsonString(broken),
          throwsA(
            isA<CharacterJsonValidationException>().having(
              (e) => e.code,
              'code',
              CharacterJsonErrorCode.invalidJsonSyntax,
            ),
          ),
        );
      }
    });

    test('rejects empty or whitespace-only content', () {
      for (final empty in <String>['', '   ', '\n\t  ', '\uFEFF  ']) {
        expect(
          () => validator.parseJsonString(empty),
          throwsA(
            isA<CharacterJsonValidationException>().having(
              (e) => e.code,
              'code',
              CharacterJsonErrorCode.emptyFile,
            ),
          ),
        );
      }
    });

    test('rejects non-object top-level JSON values', () {
      for (final root in <String>[
        '[]',
        '[{"name": "Aria"}]',
        '"Aria"',
        '42',
        'true',
        'null',
      ]) {
        expect(
          () => validator.parseJsonString(root),
          throwsA(
            isA<CharacterJsonValidationException>().having(
              (e) => e.code,
              'code',
              CharacterJsonErrorCode.rootNotObject,
            ),
          ),
        );
      }
    });

    test('rejects missing required name field', () {
      expect(
        () => validator.parseJsonString('{"description": "No name here."}'),
        throwsA(
          isA<CharacterJsonValidationException>()
              .having(
                (e) => e.code,
                'code',
                CharacterJsonErrorCode.missingRequiredField,
              )
              .having((e) => e.fieldName, 'fieldName', 'name'),
        ),
      );
    });

    test('rejects blank or whitespace-only name field', () {
      expect(
        () => validator.parseJsonString('{"name": "   "}'),
        throwsA(
          isA<CharacterJsonValidationException>()
              .having(
                (e) => e.code,
                'code',
                CharacterJsonErrorCode.emptyRequiredField,
              )
              .having((e) => e.fieldName, 'fieldName', 'name'),
        ),
      );
    });

    test('rejects unknown or unsupported keys strictly', () {
      expect(
        () => validator.parseJsonString(
          '{"name": "Aria", "zebra": "x", "alpha": "y"}',
        ),
        throwsA(
          isA<CharacterJsonValidationException>()
              .having(
                (e) => e.code,
                'code',
                CharacterJsonErrorCode.unsupportedKeys,
              )
              .having((e) => e.unknownKeys, 'unknownKeys', <String>[
                'alpha',
                'zebra',
              ]),
        ),
      );

      // Internal metadata or wrong-cased keys must also be rejected.
      for (final invalidKey in <String>[
        'id',
        'avatarPath',
        'createdAt',
        'first_message',
        'dialog',
        'systemPrompt',
      ]) {
        expect(
          () =>
              validator.parseJsonString('{"name": "Aria", "$invalidKey": "v"}'),
          throwsA(
            isA<CharacterJsonValidationException>()
                .having(
                  (e) => e.code,
                  'code',
                  CharacterJsonErrorCode.unsupportedKeys,
                )
                .having((e) => e.unknownKeys, 'unknownKeys', <String>[
                  invalidKey,
                ]),
          ),
        );
      }
    });

    test('rejects non-string field values', () {
      final invalidCases = <({String json, String expectedField})>[
        (json: '{"name": 123}', expectedField: 'name'),
        (json: '{"name": null}', expectedField: 'name'),
        (
          json: '{"name": "Aria", "description": null}',
          expectedField: 'description',
        ),
        (
          json: '{"name": "Aria", "personality": ["calm"]}',
          expectedField: 'personality',
        ),
        (
          json: '{"name": "Aria", "scenario": {"place": "deck"}}',
          expectedField: 'scenario',
        ),
        (
          json: '{"name": "Aria", "speakingStyle": true}',
          expectedField: 'speakingStyle',
        ),
        (
          json: '{"name": "Aria", "firstMessage": 99}',
          expectedField: 'firstMessage',
        ),
        (
          json: '{"name": "Aria", "exampleDialogue": []}',
          expectedField: 'exampleDialogue',
        ),
        (json: '{"name": "Aria", "language": 1}', expectedField: 'language'),
      ];

      for (final testCase in invalidCases) {
        expect(
          () => validator.parseJsonString(testCase.json),
          throwsA(
            isA<CharacterJsonValidationException>()
                .having(
                  (e) => e.code,
                  'code',
                  CharacterJsonErrorCode.invalidFieldType,
                )
                .having(
                  (e) => e.fieldName,
                  'fieldName',
                  testCase.expectedField,
                ),
          ),
        );
      }
    });

    test('rejects unsupported language values', () {
      for (final badLang in <String>['fr', 'jp', 'english', '']) {
        expect(
          () => validator.parseJsonString(
            '{"name": "Aria", "language": "$badLang"}',
          ),
          throwsA(
            isA<CharacterJsonValidationException>()
                .having(
                  (e) => e.code,
                  'code',
                  CharacterJsonErrorCode.invalidLanguageValue,
                )
                .having((e) => e.fieldName, 'fieldName', 'language'),
          ),
        );
      }
    });
  });

  group('CharacterJsonValidator.decodeBytesAndParse', () {
    test('rejects non-.json filenames', () {
      final validBytes = Uint8List.fromList(utf8.encode('{"name": "Aria"}'));

      for (final badName in <String>[
        'aria.txt',
        'aria.png',
        'aria',
        'aria.json.bak',
        '',
      ]) {
        expect(
          () => validator.decodeBytesAndParse(
            fileName: badName,
            bytes: validBytes,
          ),
          throwsA(
            isA<CharacterJsonValidationException>().having(
              (e) => e.code,
              'code',
              CharacterJsonErrorCode.invalidFileExtension,
            ),
          ),
        );
      }
    });

    test('accepts uppercase .JSON filename extension', () {
      final validBytes = Uint8List.fromList(utf8.encode('{"name": "Aria"}'));
      final payload = validator.decodeBytesAndParse(
        fileName: 'ARIA.JSON',
        bytes: validBytes,
      );
      expect(payload.name, 'Aria');
    });

    test('rejects empty byte array', () {
      expect(
        () => validator.decodeBytesAndParse(
          fileName: 'aria.json',
          bytes: Uint8List(0),
        ),
        throwsA(
          isA<CharacterJsonValidationException>().having(
            (e) => e.code,
            'code',
            CharacterJsonErrorCode.emptyFile,
          ),
        ),
      );
    });

    test('rejects files larger than 1 MB', () {
      final oversized = Uint8List(CharacterJsonValidator.maxFileSizeBytes + 1);
      expect(
        () => validator.decodeBytesAndParse(
          fileName: 'huge.json',
          bytes: oversized,
        ),
        throwsA(
          isA<CharacterJsonValidationException>().having(
            (e) => e.code,
            'code',
            CharacterJsonErrorCode.fileTooLarge,
          ),
        ),
      );
    });

    test('rejects invalid UTF-8 bytes', () {
      final malformedUtf8 = Uint8List.fromList(<int>[0xFF, 0xFE, 0xFD]);
      expect(
        () => validator.decodeBytesAndParse(
          fileName: 'bad.json',
          bytes: malformedUtf8,
        ),
        throwsA(
          isA<CharacterJsonValidationException>().having(
            (e) => e.code,
            'code',
            CharacterJsonErrorCode.invalidUtf8,
          ),
        ),
      );
    });
  });

  group('CharacterJsonValidator.buildTemplateJson', () {
    test(
      'generates schema-valid JSON containing all supported keys in EN and ID',
      () {
        for (final lang in AppLanguage.values) {
          final templateJson = validator.buildTemplateJson(language: lang);
          final decoded = jsonDecode(templateJson) as Map<String, dynamic>;

          expect(
            decoded.keys.toList(),
            CharacterJsonValidator.orderedSupportedKeys,
          );

          final parsed = validator.decodeBytesAndParse(
            fileName: CharacterJsonValidator.templateFileName,
            bytes: Uint8List.fromList(utf8.encode(templateJson)),
          );
          expect(parsed.name, isNotEmpty);
          expect(parsed.language, 'auto');
          expect(parsed.description, isNotEmpty);
          expect(parsed.personality, isNotEmpty);
          expect(parsed.scenario, isNotEmpty);
          expect(parsed.speakingStyle, isNotEmpty);
          expect(parsed.firstMessage, isNotEmpty);
          expect(parsed.exampleDialogue, isNotEmpty);
        }
      },
    );
  });
}
