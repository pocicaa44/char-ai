import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/brutal_theme.dart';

/// Displays a character's local profile image when available, or a deterministic
/// Neobrutalist swatch initials avatar derived from [name] with crisp ink
/// outline and zero-blur offset shadow.
class CharacterAvatar extends StatelessWidget {
  const CharacterAvatar({
    super.key,
    required this.name,
    this.avatarPath,
    this.radius = 24,
    this.shadowOffset = BrutalConstants.sSm,
  });

  final String name;
  final String? avatarPath;
  final double radius;
  final Offset shadowOffset;

  static const int _maxPathCacheEntries = 128;
  static final Map<String, bool> _readablePathCache = <String, bool>{};

  /// Invalidates cached filesystem readability status for [avatarPath] after
  /// saving or deleting a managed avatar file.
  static void invalidatePathCache(String? avatarPath) {
    final trimmed = avatarPath?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return;
    }
    _readablePathCache.remove(trimmed);
  }

  File? _resolveReadableAvatarFile() {
    final trimmed = avatarPath?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    final cached = _readablePathCache[trimmed];
    if (cached != null) {
      return cached ? File(trimmed) : null;
    }
    try {
      final file = File(trimmed);
      final readable = file.existsSync() && file.lengthSync() > 0;
      if (_readablePathCache.length >= _maxPathCacheEntries) {
        _readablePathCache.remove(_readablePathCache.keys.first);
      }
      _readablePathCache[trimmed] = readable;
      return readable ? file : null;
    } on FileSystemException {
      return null;
    }
  }

  String _initialsFor(String rawName) {
    final cleaned = rawName.trim();
    if (cleaned.isEmpty) {
      return '?';
    }
    final words = cleaned
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (words.isEmpty) {
      return '?';
    }
    if (words.length == 1) {
      final runes = words.first.runes.take(2);
      return String.fromCharCodes(runes).toUpperCase();
    }
    final firstInitial = String.fromCharCode(words[0].runes.first);
    final secondInitial = String.fromCharCode(words[1].runes.first);
    return '$firstInitial$secondInitial'.toUpperCase();
  }

  Color _seedColorFor(String rawName) {
    const swatches = BrutalThemeTokens.avatarSwatches;
    final normalized = rawName.trim().toLowerCase();
    if (normalized.isEmpty) {
      return swatches.first;
    }
    var hash = 0;
    for (final codeUnit in normalized.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7fffffff;
    }
    return swatches[hash % swatches.length];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final file = _resolveReadableAvatarFile();
    final backgroundColor = _seedColorFor(name);
    final initials = _initialsFor(name);
    final borderWidth = radius >= 36
        ? BrutalConstants.bHeavy
        : BrutalConstants.bStandard;

    final initialsWidget = Text(
      initials,
      style: TextStyle(
        fontSize: radius * 0.72,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
        color: tokens.onAccentInk,
      ),
    );

    final diameter = radius * 2;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodedCacheSize = (diameter * dpr).round().clamp(32, 512);

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor,
        border: Border.all(color: tokens.inkBorder, width: borderWidth),
        boxShadow: tokens.hardShadow(shadowOffset),
      ),
      child: ClipOval(
        child: file != null
            ? Image.file(
                file,
                width: diameter,
                height: diameter,
                cacheWidth: decodedCacheSize,
                cacheHeight: decodedCacheSize,
                gaplessPlayback: true,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(child: initialsWidget),
              )
            : Center(child: initialsWidget),
      ),
    );
  }
}
