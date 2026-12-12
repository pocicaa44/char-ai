import 'dart:convert';
import 'dart:io';

import 'package:char_ai/features/characters/data/character_json_file_service.dart';
import 'package:char_ai/features/characters/domain/character_json_schema.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test.char_ai/character_files');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('CharacterJsonFileService (Android MethodChannel)', () {
    test(
      'pickJsonFile returns PickedJsonFile on valid channel response',
      () async {
        final sampleBytes = Uint8List.fromList(utf8.encode('{"name":"Aria"}'));
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'pickJsonFile');
              return <String, Object>{
                'fileName': 'aria.json',
                'bytes': sampleBytes,
              };
            });

        final service = CharacterJsonFileService(
          channel: channel,
          isAndroidOverride: true,
        );
        final picked = await service.pickJsonFile();

        expect(picked, isNotNull);
        expect(picked!.fileName, 'aria.json');
        expect(picked.bytes, sampleBytes);
      },
    );

    test('pickJsonFile returns null when user cancels picker', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      final service = CharacterJsonFileService(
        channel: channel,
        isAndroidOverride: true,
      );
      expect(await service.pickJsonFile(), isNull);
    });

    test('pickJsonFile maps PlatformException codes cleanly', () async {
      final expectedMappings = <String, CharacterFileErrorCode>{
        'BUSY': CharacterFileErrorCode.busy,
        'FILE_TOO_LARGE': CharacterFileErrorCode.fileTooLarge,
        'PICKER_UNAVAILABLE': CharacterFileErrorCode.pickerUnavailable,
        'READ_FAILED': CharacterFileErrorCode.readFailed,
      };

      final service = CharacterJsonFileService(
        channel: channel,
        isAndroidOverride: true,
      );

      for (final entry in expectedMappings.entries) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              channel,
              (_) async => throw PlatformException(
                code: entry.key,
                message: 'Simulated error',
              ),
            );

        await expectLater(
          service.pickJsonFile(),
          throwsA(
            isA<CharacterFileTransferException>().having(
              (e) => e.code,
              'code',
              entry.value,
            ),
          ),
        );
      }
    });

    test('saveTemplateToDownloads invokes Android channel and returns SavedTemplateResult', () async {
      final templateBytes = Uint8List.fromList(
        utf8.encode(const CharacterJsonValidator().buildTemplateJson()),
      );
      Map<Object?, Object?>? receivedArgs;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'saveTemplateToDownloads');
            receivedArgs = call.arguments as Map<Object?, Object?>;
            return <String, Object>{
              'fileName': 'character_template.json',
              'location': 'Downloads/character_template.json',
            };
          });

      final service = CharacterJsonFileService(
        channel: channel,
        isAndroidOverride: true,
      );
      final saved = await service.saveTemplateToDownloads(
        fileName: CharacterJsonValidator.templateFileName,
        bytes: templateBytes,
      );

      expect(receivedArgs?['fileName'], 'character_template.json');
      expect(receivedArgs?['bytes'], templateBytes);
      expect(saved.fileName, 'character_template.json');
      expect(saved.location, 'Downloads/character_template.json');
    });

    test('saveTemplateToDownloads maps PERMISSION_DENIED cleanly', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (_) async => throw PlatformException(
              code: 'PERMISSION_DENIED',
              message: 'Permission denied',
            ),
          );

      final service = CharacterJsonFileService(
        channel: channel,
        isAndroidOverride: true,
      );

      await expectLater(
        service.saveTemplateToDownloads(
          fileName: 'character_template.json',
          bytes: Uint8List.fromList(utf8.encode('{}')),
        ),
        throwsA(
          isA<CharacterFileTransferException>().having(
            (e) => e.code,
            'code',
            CharacterFileErrorCode.permissionDenied,
          ),
        ),
      );
    });
  });

  group('CharacterJsonFileService (non-Android fallback)', () {
    test(
      'writes character_template.json to downloads directory cleanly',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'char_ai_dl_test_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final templateJson = const CharacterJsonValidator().buildTemplateJson();
        final bytes = Uint8List.fromList(utf8.encode(templateJson));

        final service = CharacterJsonFileService(
          isAndroidOverride: false,
          downloadsDirectoryProvider: () async => tempDir,
          documentsDirectoryProvider: () async => tempDir,
        );

        final saved = await service.saveTemplateToDownloads(
          fileName: CharacterJsonValidator.templateFileName,
          bytes: bytes,
        );

        final expectedFile = File(
          p.join(tempDir.path, 'character_template.json'),
        );
        expect(await expectedFile.exists(), isTrue);
        expect(await expectedFile.readAsString(), templateJson);
        expect(saved.fileName, 'character_template.json');
        expect(saved.location, expectedFile.path);
      },
    );

    test(
      'falls back to documents directory when downloads directory is null',
      () async {
        final docsDir = await Directory.systemTemp.createTemp(
          'char_ai_docs_test_',
        );
        addTearDown(() async {
          if (await docsDir.exists()) {
            await docsDir.delete(recursive: true);
          }
        });

        final bytes = Uint8List.fromList(utf8.encode('{"name":"Test"}'));
        final service = CharacterJsonFileService(
          isAndroidOverride: false,
          downloadsDirectoryProvider: () async => null,
          documentsDirectoryProvider: () async => docsDir,
        );

        final saved = await service.saveTemplateToDownloads(
          fileName: 'character_template.json',
          bytes: bytes,
        );

        final expectedFile = File(
          p.join(docsDir.path, 'character_template.json'),
        );
        expect(await expectedFile.exists(), isTrue);
        expect(saved.location, expectedFile.path);
      },
    );
  });
}
