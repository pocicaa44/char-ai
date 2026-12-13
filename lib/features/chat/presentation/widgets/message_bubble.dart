import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/brutal_theme.dart';
import '../../../characters/presentation/widgets/character_avatar.dart';
import '../../domain/chat_models.dart';
import '../../domain/chat_text_parser.dart';
import '../../domain/response_sanitizer.dart';

/// Displays a single conversation turn in Neobrutalist styling for user,
/// assistant, and system messages, with `*italic*`/`**bold**` typography
/// rendering, hard offset shadows, and blocky live streaming indicators.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.role,
    required this.content,
    this.characterName,
    this.characterAvatarPath,
    this.isStreaming = false,
    this.isAwaitingFirstToken = false,
    this.onLongPress,
  });

  final ChatRole role;
  final String content;
  final String? characterName;
  final String? characterAvatarPath;
  final bool isStreaming;
  final bool isAwaitingFirstToken;
  final VoidCallback? onLongPress;

  static const int _maxCacheEntries = 128;
  static final Map<String, List<ChatTextSegment>> _typographyCache =
      <String, List<ChatTextSegment>>{};
  static final Map<String, String> _sanitizedCache = <String, String>{};

  static List<ChatTextSegment> _cachedTypography(
    String text, {
    required bool cacheable,
  }) {
    if (!cacheable) {
      return parseChatTypography(text);
    }
    final cached = _typographyCache[text];
    if (cached != null) {
      return cached;
    }
    final parsed = parseChatTypography(text);
    if (_typographyCache.length >= _maxCacheEntries) {
      _typographyCache.remove(_typographyCache.keys.first);
    }
    _typographyCache[text] = parsed;
    return parsed;
  }

  static String _cachedSanitize(String text, {required bool cacheable}) {
    if (!cacheable) {
      return _sanitizer.sanitize(text).text;
    }
    final cached = _sanitizedCache[text];
    if (cached != null) {
      return cached;
    }
    final cleaned = _sanitizer.sanitize(text).text;
    if (_sanitizedCache.length >= _maxCacheEntries) {
      _sanitizedCache.remove(_sanitizedCache.keys.first);
    }
    _sanitizedCache[text] = cleaned;
    return cleaned;
  }

  List<InlineSpan> _buildTypographySpans({
    required String text,
    required TextStyle baseStyle,
    required Color italicColor,
    Widget? trailingWidget,
  }) {
    final segments = _cachedTypography(text, cacheable: !isStreaming);
    final spans = <InlineSpan>[
      for (final segment in segments)
        TextSpan(
          text: segment.text,
          style: baseStyle.copyWith(
            fontWeight: segment.isBold ? FontWeight.w800 : baseStyle.fontWeight,
            fontStyle: segment.isItalic ? FontStyle.italic : FontStyle.normal,
            color: segment.isItalic && !segment.isBold
                ? italicColor
                : baseStyle.color,
          ),
        ),
      if (trailingWidget != null)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(left: 5),
            child: trailingWidget,
          ),
        ),
    ];
    return spans;
  }

  static const ResponseSanitizer _sanitizer = ResponseSanitizer();

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final rawContent = role == ChatRole.assistant
        ? _cachedSanitize(content, cacheable: !isStreaming)
        : content;
    final displayContent = isStreaming
        ? rawContent.trimLeft()
        : rawContent.trim();

    if (role == ChatRole.system) {
      return RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: tokens.bgSurfaceAlt,
                borderRadius: BorderRadius.circular(BrutalConstants.rPill),
                border: Border.all(
                  color: tokens.inkBorder,
                  width: BrutalConstants.bMicro,
                ),
              ),
              child: Text(
                displayContent,
                textAlign: TextAlign.center,
                style: BrutalTypography.captionMeta(tokens.inkPrimary)
                    .copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          ),
        ),
      );
    }

    final isUser = role == ChatRole.user;

    if (isUser) {
      final userBaseStyle = BrutalTypography.bodyChat(tokens.onAccentInk);
      Widget bubble = Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: tokens.accentYellow,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(BrutalConstants.rBrutal),
            topRight: Radius.circular(BrutalConstants.rBrutal),
            bottomLeft: Radius.circular(BrutalConstants.rBrutal),
            bottomRight: Radius.circular(2),
          ),
          border: Border.all(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
          boxShadow: tokens.hardShadow(BrutalConstants.sMd),
        ),
        child: Text.rich(
          TextSpan(
            style: userBaseStyle,
            children: _buildTypographySpans(
              text: displayContent,
              baseStyle: userBaseStyle,
              italicColor: tokens.userItalicInk,
            ),
          ),
        ),
      );

      if (onLongPress != null) {
        bubble = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: onLongPress,
          child: bubble,
        );
      }

      return RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(48, 6, 16, 10),
          child: Align(alignment: Alignment.centerRight, child: bubble),
        ),
      );
    }

    final displayName = (characterName ?? '').trim();
    final assistantBaseStyle = BrutalTypography.bodyChat(tokens.inkPrimary);

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 24, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: CharacterAvatar(
                name: displayName.isEmpty ? 'AI' : displayName,
                avatarPath: characterAvatarPath,
                radius: 16,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (displayName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 5),
                      child: Text(
                        displayName,
                        style: BrutalTypography.captionMeta(tokens.inkPrimary)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.bgSurface,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(2),
                        topRight: Radius.circular(BrutalConstants.rBrutal),
                        bottomLeft: Radius.circular(BrutalConstants.rBrutal),
                        bottomRight: Radius.circular(BrutalConstants.rBrutal),
                      ),
                      border: Border.all(
                        color: tokens.inkBorder,
                        width: BrutalConstants.bStandard,
                      ),
                      boxShadow: tokens.hardShadow(BrutalConstants.sMd),
                    ),
                    child: isStreaming && isAwaitingFirstToken
                        ? _TypingDotsIndicator(tokens: tokens)
                        : Text.rich(
                            TextSpan(
                              style: assistantBaseStyle,
                              children: _buildTypographySpans(
                                text: displayContent,
                                baseStyle: assistantBaseStyle,
                                italicColor: tokens.inkMuted,
                                trailingWidget: isStreaming
                                    ? _StreamingCursorIndicator(tokens: tokens)
                                    : null,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDotsIndicator extends StatefulWidget {
  const _TypingDotsIndicator({required this.tokens});

  final BrutalThemeTokens tokens;

  @override
  State<_TypingDotsIndicator> createState() => _TypingDotsIndicatorState();
}

class _TypingDotsIndicatorState extends State<_TypingDotsIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final colors = <Color>[
      widget.tokens.accentYellow,
      widget.tokens.accentBlue,
      widget.tokens.accentPink,
    ];

    Widget buildSquare(Color color, double offsetY) {
      return Transform.translate(
        offset: Offset(0, offsetY),
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: widget.tokens.inkBorder,
              width: BrutalConstants.bMicro,
            ),
          ),
        ),
      );
    }

    if (disableAnimations) {
      return SizedBox(
        height: 20,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (index) {
            return Padding(
              padding: EdgeInsets.only(right: index < 2 ? 6 : 0),
              child: buildSquare(colors[index], 0),
            );
          }),
        ),
      );
    }

    return SizedBox(
      height: 20,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(3, (index) {
              final phase = (_controller.value * 2 * math.pi) - (index * 0.9);
              final lift = -math.max(0.0, math.sin(phase)) * 4.5;
              return Padding(
                padding: EdgeInsets.only(right: index < 2 ? 6 : 0),
                child: buildSquare(colors[index], lift),
              );
            }),
          );
        },
      ),
    );
  }
}

class _StreamingCursorIndicator extends StatefulWidget {
  const _StreamingCursorIndicator({required this.tokens});

  final BrutalThemeTokens tokens;

  @override
  State<_StreamingCursorIndicator> createState() =>
      _StreamingCursorIndicatorState();
}

class _StreamingCursorIndicatorState extends State<_StreamingCursorIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);
    _opacityAnimation = Tween<double>(
      begin: 0.25,
      end: 1.0,
    ).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final cursor = Container(
      width: 8,
      height: 16,
      decoration: BoxDecoration(
        color: widget.tokens.accentYellow,
        border: Border.all(
          color: widget.tokens.inkBorder,
          width: BrutalConstants.bMicro,
        ),
      ),
    );

    if (disableAnimations) {
      return cursor;
    }

    return FadeTransition(opacity: _opacityAnimation, child: cursor);
  }
}
