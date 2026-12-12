import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_exceptions.dart';

/// Machine-readable error categories for JSON file picking and template saving.
enum CharacterFileErrorCode {
  busy,
  permissionDenied,
  fileTooLarge,
  pickerUnavailable,
  readFailed,
  saveFailed,
  unsupportedPlatform,
}

/// Typed exception raised by [CharacterJsonFileService] when picking a file or
/// writing the JSON template fails.
class CharacterFileTransferException extends AppException {
  const CharacterFileTransferException({
    required this.code,
    required String message,
    super.cause,
  }) : super(message);

  final CharacterFileErrorCode code;
}

/// Metadata and raw bytes returned after the user selects a single file.
class PickedJsonFile {
  const PickedJsonFile({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;
}

/// Outcome returned after saving `character_template.json` to device storage.
class SavedTemplateResult {
  const SavedTemplateResult({required this.fileName, required this.location});

  final String fileName;
  final String location;
}

/// Handles selecting a single character `.json` file and saving the starter
/// template to the device's public Downloads folder.
///
/// On Android, delegates directly to `MainActivity`'s `MethodChannel`:
/// - Picking uses Android Storage Access Framework (`ACTION_OPEN_DOCUMENT`),
///   requiring zero storage permissions on all Android versions.
/// - Saving uses Scoped Storage `MediaStore.Downloads` on Android 10+ (API 29+)
///   with zero runtime permissions, and legacy `Environment.DIRECTORY_DOWNLOADS`
///   with runtime `WRITE_EXTERNAL_STORAGE` on Android 7–9 (API 24–28).
class CharacterJsonFileService {
  CharacterJsonFileService({
    MethodChannel? channel,
    this.isAndroidOverride,
    Future<Directory?> Function()? downloadsDirectoryProvider,
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _channel = channel ?? defaultChannel,
       _downloadsDirectoryProvider =
           downloadsDirectoryProvider ?? getDownloadsDirectory,
       _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const String channelName = 'com.example.char_ai/character_files';
  static const MethodChannel defaultChannel = MethodChannel(channelName);

  final MethodChannel _channel;
  final bool? isAndroidOverride;
  final Future<Directory?> Function() _downloadsDirectoryProvider;
  final Future<Directory> Function() _documentsDirectoryProvider;

  bool get _isAndroid => isAndroidOverride ?? Platform.isAndroid;

  /// Opens the platform document picker to select a single `.json` file.
  ///
  /// Returns `null` if the user cancels the picker.
  Future<PickedJsonFile?> pickJsonFile() async {
    if (!_isAndroid) {
      throw const CharacterFileTransferException(
        code: CharacterFileErrorCode.unsupportedPlatform,
        message: 'File picking is not supported on this platform.',
      );
    }

    try {
      final raw = await _channel.invokeMethod<Object?>('pickJsonFile');
      if (raw == null) {
        return null;
      }
      if (raw is! Map) {
        throw const CharacterFileTransferException(
          code: CharacterFileErrorCode.readFailed,
          message: 'Unable to read the selected file.',
        );
      }

      final fileName = raw['fileName'];
      final rawBytes = raw['bytes'];
      if (fileName is! String || rawBytes is! Uint8List) {
        throw const CharacterFileTransferException(
          code: CharacterFileErrorCode.readFailed,
          message: 'Unable to read the selected file.',
        );
      }

      return PickedJsonFile(fileName: fileName, bytes: rawBytes);
    } on CharacterFileTransferException {
      rethrow;
    } on PlatformException catch (error) {
      throw _mapPlatformException(error, isSaveOperation: false);
    } on MissingPluginException catch (error) {
      throw CharacterFileTransferException(
        code: CharacterFileErrorCode.pickerUnavailable,
        message: 'File picker is unavailable.',
        cause: error,
      );
    }
  }

  /// Saves [bytes] as [fileName] directly into the device's public `Downloads`
  /// folder (or Documents container fallback on non-Android platforms).
  Future<SavedTemplateResult> saveTemplateToDownloads({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final safeName = p.basename(fileName.trim());
    if (safeName.isEmpty || bytes.isEmpty) {
      throw const CharacterFileTransferException(
        code: CharacterFileErrorCode.saveFailed,
        message: 'Template content is empty.',
      );
    }

    if (_isAndroid) {
      try {
        final raw = await _channel.invokeMethod<Object?>(
          'saveTemplateToDownloads',
          <String, Object>{'fileName': safeName, 'bytes': bytes},
        );
        if (raw is! Map) {
          throw const CharacterFileTransferException(
            code: CharacterFileErrorCode.saveFailed,
            message: 'Could not save template to Downloads.',
          );
        }

        final savedName = raw['fileName'] is String
            ? raw['fileName'] as String
            : safeName;
        final location = raw['location'] is String
            ? raw['location'] as String
            : 'Downloads/$savedName';

        return SavedTemplateResult(fileName: savedName, location: location);
      } on CharacterFileTransferException {
        rethrow;
      } on PlatformException catch (error) {
        throw _mapPlatformException(error, isSaveOperation: true);
      } on MissingPluginException catch (error) {
        throw CharacterFileTransferException(
          code: CharacterFileErrorCode.saveFailed,
          message: 'Download storage is unavailable.',
          cause: error,
        );
      }
    }

    // Non-Android fallback (e.g. iOS Files Documents container or Desktop Downloads).
    try {
      final downloadsDir = await _downloadsDirectoryProvider();
      final targetDir = downloadsDir ?? await _documentsDirectoryProvider();
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final outFile = File(p.join(targetDir.path, safeName));
      await outFile.writeAsBytes(bytes, flush: true);
      return SavedTemplateResult(fileName: safeName, location: outFile.path);
    } on FileSystemException catch (error) {
      throw CharacterFileTransferException(
        code: CharacterFileErrorCode.saveFailed,
        message: 'Could not save template file.',
        cause: error,
      );
    }
  }

  CharacterFileTransferException _mapPlatformException(
    PlatformException error, {
    required bool isSaveOperation,
  }) {
    final code = switch (error.code) {
      'BUSY' => CharacterFileErrorCode.busy,
      'PERMISSION_DENIED' => CharacterFileErrorCode.permissionDenied,
      'FILE_TOO_LARGE' => CharacterFileErrorCode.fileTooLarge,
      'PICKER_UNAVAILABLE' => CharacterFileErrorCode.pickerUnavailable,
      'READ_FAILED' => CharacterFileErrorCode.readFailed,
      'SAVE_FAILED' => CharacterFileErrorCode.saveFailed,
      _ =>
        isSaveOperation
            ? CharacterFileErrorCode.saveFailed
            : CharacterFileErrorCode.readFailed,
    };

    return CharacterFileTransferException(
      code: code,
      message: error.message ?? 'File operation failed.',
      cause: error,
    );
  }
}
