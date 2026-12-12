import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../presentation/widgets/character_avatar.dart';

/// Picks and optimizes character profile photos into compact compressed local
/// JPEG files stored inside the application's private documents directory.
class CharacterAvatarService {
  CharacterAvatarService({
    ImagePicker? imagePicker,
    Uuid? uuid,
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _imagePicker = imagePicker ?? ImagePicker(),
       _uuid = uuid ?? const Uuid(),
       _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  /// Maximum width/height in pixels for compressed character avatars.
  static const double maxAvatarDimension = 512;

  /// JPEG compression quality (0-100) balancing sharpness and small file size.
  static const int avatarJpegQuality = 75;

  static const String _avatarsFolderName = 'avatars';

  final ImagePicker _imagePicker;
  final Uuid _uuid;
  final Future<Directory> Function() _documentsDirectoryProvider;

  /// Opens the device photo picker or camera with native downscaling and JPEG
  /// compression, then copies the optimized image into permanent app storage.
  ///
  /// Returns `null` if the user cancels the picker.
  Future<String?> pickAndOptimizeAvatar({
    ImageSource source = ImageSource.gallery,
  }) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: maxAvatarDimension,
      maxHeight: maxAvatarDimension,
      imageQuality: avatarJpegQuality,
      requestFullMetadata: false,
    );

    if (picked == null) {
      return null;
    }

    final avatarsDir = await _ensureAvatarsDirectory();
    final targetPath = p.join(avatarsDir.path, 'avatar_${_uuid.v4()}.jpg');
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      return null;
    }

    final outFile = File(targetPath);
    await outFile.writeAsBytes(bytes, flush: true);
    CharacterAvatar.invalidatePathCache(outFile.path);
    return outFile.path;
  }

  /// Safely deletes a managed local avatar file inside the app's `avatars/`
  /// folder. Ignores null/empty paths, external paths, or already-missing files.
  Future<void> deleteManagedAvatar(String? avatarPath) async {
    final trimmed = avatarPath?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return;
    }

    try {
      final docsDir = await _documentsDirectoryProvider();
      final avatarsDirPath = p.normalize(
        p.join(docsDir.path, _avatarsFolderName),
      );
      final normalizedTarget = p.normalize(trimmed);

      if (!p.isWithin(avatarsDirPath, normalizedTarget)) {
        return;
      }

      final file = File(normalizedTarget);
      if (await file.exists()) {
        await file.delete();
      }
      CharacterAvatar.invalidatePathCache(normalizedTarget);
    } on FileSystemException {
      // Best-effort cleanup; ignore filesystem race errors.
    }
  }

  Future<Directory> _ensureAvatarsDirectory() async {
    final docsDir = await _documentsDirectoryProvider();
    final avatarsDir = Directory(p.join(docsDir.path, _avatarsFolderName));
    if (!await avatarsDir.exists()) {
      await avatarsDir.create(recursive: true);
    }
    return avatarsDir;
  }
}
