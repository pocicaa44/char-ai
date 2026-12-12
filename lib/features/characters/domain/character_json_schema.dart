import 'dart:convert';
import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exceptions.dart';
import '../../../core/localization/app_language.dart';

/// Machine-readable validation error codes for character JSON imports.
enum CharacterJsonErrorCode {
  invalidFileExtension,
  emptyFile,
  fileTooLarge,
  invalidUtf8,
  invalidJsonSyntax,
  rootNotObject,
  unsupportedKeys,
  missingRequiredField,
  emptyRequiredField,
  invalidFieldType,
  invalidLanguageValue,
}

/// Typed validation error thrown when an imported character JSON file fails
/// strict schema, type, or syntax checks.
class CharacterJsonValidationException extends AppException {
  const CharacterJsonValidationException({
    required this.code,
    required String message,
    this.fieldName,
    this.unknownKeys = const <String>[],
    this.invalidValue,
    super.cause,
  }) : super(message);

  final CharacterJsonErrorCode code;
  final String? fieldName;
  final List<String> unknownKeys;
  final String? invalidValue;
}

/// Validated, normalized character creation payload parsed from a `.json` file.
///
/// Mirrors every editable field in the Character Creation flow.
class CharacterImportPayload {
  const CharacterImportPayload({
    required this.name,
    this.language = AppConstants.defaultCharacterLanguage,
    this.description = '',
    this.personality = '',
    this.scenario = '',
    this.speakingStyle = '',
    this.firstMessage = '',
    this.exampleDialogue = '',
  });

  final String name;
  final String language;
  final String description;
  final String personality;
  final String scenario;
  final String speakingStyle;
  final String firstMessage;
  final String exampleDialogue;

  /// Serializes this payload using the canonical ordered character JSON keys.
  Map<String, String> toJson() {
    return <String, String>{
      'name': name,
      'language': language,
      'description': description,
      'personality': personality,
      'scenario': scenario,
      'speakingStyle': speakingStyle,
      'firstMessage': firstMessage,
      'exampleDialogue': exampleDialogue,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CharacterImportPayload &&
        other.name == name &&
        other.language == language &&
        other.description == description &&
        other.personality == personality &&
        other.scenario == scenario &&
        other.speakingStyle == speakingStyle &&
        other.firstMessage == firstMessage &&
        other.exampleDialogue == exampleDialogue;
  }

  @override
  int get hashCode => Object.hash(
    name,
    language,
    description,
    personality,
    scenario,
    speakingStyle,
    firstMessage,
    exampleDialogue,
  );

  @override
  String toString() =>
      'CharacterImportPayload(name: $name, language: $language)';
}

/// Pure-Dart strict validator, parser, and template generator for single-character
/// `.json` import files.
class CharacterJsonValidator {
  const CharacterJsonValidator();

  /// Filename used when downloading the starter JSON template to Downloads.
  static const String templateFileName = 'character_template.json';

  /// Hard file size ceiling (1 MB) to protect mobile memory when reading files.
  static const int maxFileSizeBytes = 1024 * 1024;

  /// Exact ordered set of JSON keys supported by the Character Creation flow.
  static const List<String> orderedSupportedKeys = <String>[
    'name',
    'language',
    'description',
    'personality',
    'scenario',
    'speakingStyle',
    'firstMessage',
    'exampleDialogue',
  ];

  /// Exact set of allowed top-level JSON keys. Any other key is rejected.
  static const Set<String> supportedKeys = <String>{
    'name',
    'language',
    'description',
    'personality',
    'scenario',
    'speakingStyle',
    'firstMessage',
    'exampleDialogue',
  };

  /// Keys required for a valid character import.
  static const Set<String> requiredKeys = <String>{'name'};

  /// Exact supported values for the `language` field.
  static const Set<String> supportedLanguages = <String>{'auto', 'en', 'id'};

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  /// Validates file name and byte size constraints before reading/parsing.
  void validateFileMeta({required String fileName, required int byteLength}) {
    final trimmedName = fileName.trim();
    if (trimmedName.isEmpty || !trimmedName.toLowerCase().endsWith('.json')) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.invalidFileExtension,
        message: 'Please select a .json file.',
      );
    }
    if (byteLength <= 0) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.emptyFile,
        message: 'The selected file is empty.',
      );
    }
    if (byteLength > maxFileSizeBytes) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.fileTooLarge,
        message: 'File is too large. Maximum size is 1 MB.',
      );
    }
  }

  /// Validates file metadata, decodes UTF-8 bytes strictly, and parses/validates
  /// the character JSON payload.
  CharacterImportPayload decodeBytesAndParse({
    required String fileName,
    required Uint8List bytes,
  }) {
    validateFileMeta(fileName: fileName, byteLength: bytes.length);

    final String decodedText;
    try {
      decodedText = utf8.decode(bytes, allowMalformed: false);
    } on FormatException catch (error) {
      throw CharacterJsonValidationException(
        code: CharacterJsonErrorCode.invalidUtf8,
        message: 'File must be valid UTF-8 text.',
        cause: error,
      );
    }

    return parseJsonString(decodedText);
  }

  /// Strictly parses and validates a raw JSON string against the character schema.
  CharacterImportPayload parseJsonString(String rawJson) {
    final withoutBom = rawJson.startsWith('\uFEFF')
        ? rawJson.substring(1)
        : rawJson;
    final trimmed = withoutBom.trim();
    if (trimmed.isEmpty) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.emptyFile,
        message: 'The selected file is empty.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException catch (error) {
      throw CharacterJsonValidationException(
        code: CharacterJsonErrorCode.invalidJsonSyntax,
        message: 'Invalid JSON syntax.',
        cause: error,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.rootNotObject,
        message: 'JSON root must be an object.',
      );
    }

    final map = decoded;

    final unknownKeys =
        map.keys
            .where((key) => !supportedKeys.contains(key))
            .toList(growable: false)
          ..sort();
    if (unknownKeys.isNotEmpty) {
      final joined = unknownKeys.join(', ');
      throw CharacterJsonValidationException(
        code: CharacterJsonErrorCode.unsupportedKeys,
        unknownKeys: List<String>.unmodifiable(unknownKeys),
        message: unknownKeys.length == 1
            ? 'Unsupported field: $joined.'
            : 'Unsupported fields: $joined.',
      );
    }

    if (!map.containsKey('name')) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.missingRequiredField,
        fieldName: 'name',
        message: 'Missing required field: name.',
      );
    }

    final rawName = map['name'];
    if (rawName is! String) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.invalidFieldType,
        fieldName: 'name',
        message: 'Field "name" must be text.',
      );
    }

    final normalizedName = rawName.trim();
    if (normalizedName.isEmpty) {
      throw const CharacterJsonValidationException(
        code: CharacterJsonErrorCode.emptyRequiredField,
        fieldName: 'name',
        message: 'Character name cannot be empty.',
      );
    }

    for (final key in orderedSupportedKeys) {
      if (key == 'name' || !map.containsKey(key)) {
        continue;
      }
      if (map[key] is! String) {
        throw CharacterJsonValidationException(
          code: CharacterJsonErrorCode.invalidFieldType,
          fieldName: key,
          message: 'Field "$key" must be text.',
        );
      }
    }

    var normalizedLanguage = AppConstants.defaultCharacterLanguage;
    if (map.containsKey('language')) {
      final rawLanguage = (map['language'] as String).trim();
      final lowerLanguage = rawLanguage.toLowerCase();
      if (!supportedLanguages.contains(lowerLanguage)) {
        throw CharacterJsonValidationException(
          code: CharacterJsonErrorCode.invalidLanguageValue,
          fieldName: 'language',
          invalidValue: rawLanguage,
          message: 'Invalid language "$rawLanguage". Use auto, en, or id.',
        );
      }
      normalizedLanguage = lowerLanguage;
    }

    String readOptionalText(String key) {
      final value = map[key] as String?;
      return value?.trim() ?? '';
    }

    return CharacterImportPayload(
      name: normalizedName,
      language: normalizedLanguage,
      description: readOptionalText('description'),
      personality: readOptionalText('personality'),
      scenario: readOptionalText('scenario'),
      speakingStyle: readOptionalText('speakingStyle'),
      firstMessage: readOptionalText('firstMessage'),
      exampleDialogue: readOptionalText('exampleDialogue'),
    );
  }

  /// Generates a ready-to-edit, schema-valid `character_template.json` string.
  String buildTemplateJson({AppLanguage language = AppLanguage.en}) {
    final payload = language == AppLanguage.id
        ? const CharacterImportPayload(
            name: 'Aria Vance',
            language: 'auto',
            description: 'Arsiparis stasiun orbit dengan jaket penerbang lusuh dan mata tajam yang selalu mengamati detail kecil.',
            personality: 'Tenang, ingin tahu, jenaka, dan setia kawan.',
            scenario: '{{char}} dan {{user}} bertemu di dek observasi Horizon Station saat badai matahari memutus komunikasi.',
            speakingStyle: 'Santai, hangat, pakai aku/kamu, sesekali menyelipkan humor kering.',
            firstMessage: '*Mengetuk kaca observasi pelan lalu menoleh ke arahmu.* Hei {{user}}, kirain cuma aku yang masih bangun jam segini.',
            exampleDialogue:
                '{{user}}: Lagi ngapain di sini sendirian?\n'
                '{{char}}: *tersenyum tipis* Lagi cari udara segar aja kok, sekalian ngecek log bintang.',
          )
        : const CharacterImportPayload(
            name: 'Aria Vance',
            language: 'auto',
            description: 'Orbital archivist in a weathered flight jacket with sharp eyes for small details.',
            personality: 'Calm, curious, witty, and fiercely loyal.',
            scenario: '{{char}} and {{user}} cross paths on the observation deck of Horizon Station during a solar storm.',
            speakingStyle: 'Warm, grounded, and dryly humorous.',
            firstMessage: '*Taps the viewport glass lightly before glancing over.* Hey {{user}}, thought I was the only one still awake up here.',
            exampleDialogue:
                '{{user}}: What brings you here?\n'
                '{{char}}: *smiles faintly* Looking for a quiet view and someone worth talking to.',
          );

    return '${_prettyEncoder.convert(payload.toJson())}\n';
  }
}
