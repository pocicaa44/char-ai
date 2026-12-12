import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Shared geometry, stroke, shadow, and motion constants for the `char_ai`
/// Neobrutalism UI/UX system (see `DESIGN.md`).
abstract final class BrutalConstants {
  // Unified 4-tier border radius scale.
  static const double rSharp = 0.0;
  static const double rTag = 6.0;
  static const double rBrutal = 10.0;
  static const double rSheetTop = 16.0;
  static const double rPill = 999.0;

  // Calibrated mobile stroke widths (360-412 dp viewports).
  static const double bMicro = 1.5;
  static const double bStandard = 2.0;
  static const double bHeavy = 2.5;

  // Zero-blur hard directional shadow offsets.
  static const Offset sNone = Offset.zero;
  static const Offset sSm = Offset(2, 2);
  static const Offset sMd = Offset(4, 4);
  static const Offset sLg = Offset(6, 6);

  // Tactile mechanical press physics.
  static const Duration pressDuration = Duration(milliseconds: 85);
  static const Curve pressCurve = Curves.easeOutCubic;

  // Android touch ergonomics.
  static const double minTouchTarget = 48.0;
}

/// Complete light ("Warm Paper") and dark ("Graphite Ink") Neobrutalism
/// color tokens registered via [ThemeData.extensions].
@immutable
class BrutalThemeTokens extends ThemeExtension<BrutalThemeTokens> {
  const BrutalThemeTokens({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceAlt,
    required this.bgAppBar,
    required this.inkPrimary,
    required this.inkMuted,
    required this.inkBorder,
    required this.inkShadow,
    required this.disabledBg,
    required this.disabledInk,
    required this.disabledBorder,
    required this.errorText,
    required this.accentYellow,
    required this.accentBlue,
    required this.accentPink,
    required this.accentGreen,
    required this.accentCoral,
    required this.dangerRed,
    required this.onAccentInk,
    required this.userItalicInk,
  });

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceAlt;
  final Color bgAppBar;
  final Color inkPrimary;
  final Color inkMuted;
  final Color inkBorder;
  final Color inkShadow;
  final Color disabledBg;
  final Color disabledInk;
  final Color disabledBorder;
  final Color errorText;
  final Color accentYellow;
  final Color accentBlue;
  final Color accentPink;
  final Color accentGreen;
  final Color accentCoral;
  final Color dangerRed;
  final Color onAccentInk;
  final Color userItalicInk;

  /// Light mode ("Warm Paper"): crisp black ink borders and hard shadows on
  /// warm paper canvas and pure white surfaces.
  static const BrutalThemeTokens light = BrutalThemeTokens(
    bgCanvas: Color(0xFFF4F4F0),
    bgSurface: Color(0xFFFFFFFF),
    bgSurfaceAlt: Color(0xFFEAEAE2),
    bgAppBar: Color(0xFFFFFFFF),
    inkPrimary: Color(0xFF0D0D0D),
    inkMuted: Color(0xFF4A4A45),
    inkBorder: Color(0xFF000000),
    inkShadow: Color(0xFF000000),
    disabledBg: Color(0xFFDCDCD3),
    disabledInk: Color(0xFF7A7A72),
    disabledBorder: Color(0xFF8C8C82),
    errorText: Color(0xFFC62828),
    accentYellow: Color(0xFFFFD700),
    accentBlue: Color(0xFF89CFF0),
    accentPink: Color(0xFFFF9BDE),
    accentGreen: Color(0xFF90EE90),
    accentCoral: Color(0xFFFF7F50),
    dangerRed: Color(0xFFFF6961),
    onAccentInk: Color(0xFF000000),
    userItalicInk: Color(0xFF2B2600),
  );

  /// Dark mode ("Graphite Ink"): elevated cool-slate canvas (`#24262E`) and
  /// lifted card surfaces (`#363A46`) so pure `#000000` ink borders and
  /// `#000000` hard drop shadows remain chunky and crisp, paired with
  /// glare-tamed vibrant accents that always use `#000000` foreground ink.
  static const BrutalThemeTokens dark = BrutalThemeTokens(
    bgCanvas: Color(0xFF24262E),
    bgSurface: Color(0xFF363A46),
    bgSurfaceAlt: Color(0xFF2C2F39),
    bgAppBar: Color(0xFF2C2F39),
    inkPrimary: Color(0xFFF4F4F0),
    inkMuted: Color(0xFFC2C5D0),
    inkBorder: Color(0xFF000000),
    inkShadow: Color(0xFF000000),
    disabledBg: Color(0xFF2A2D36),
    disabledInk: Color(0xFF9397A8),
    disabledBorder: Color(0xFF121318),
    errorText: Color(0xFFFF8A84),
    accentYellow: Color(0xFFF5CC36),
    accentBlue: Color(0xFF74BCE0),
    accentPink: Color(0xFFF08CCB),
    accentGreen: Color(0xFF7CD986),
    accentCoral: Color(0xFFF07850),
    dangerRed: Color(0xFFF0645C),
    onAccentInk: Color(0xFF000000),
    userItalicInk: Color(0xFF2B2600),
  );

  /// Deterministic 10-swatch Neobrutalist avatar palette (all >= 7.5:1
  /// contrast against `#000000` initials).
  static const List<Color> avatarSwatches = <Color>[
    Color(0xFFFFD700), // Electric Gold
    Color(0xFF89CFF0), // Sky Cyan
    Color(0xFFFF9BDE), // Bubblegum Pink
    Color(0xFF90EE90), // Mint Punch
    Color(0xFFFF9F68), // Tangerine
    Color(0xFFC5A3FF), // Lavender Pop
    Color(0xFFC8F560), // Lime Acid
    Color(0xFFFF7A70), // Coral Red
    Color(0xFF7CE8D8), // Aqua Mint
    Color(0xFFFFE875), // Buttercream
  ];

  /// Returns a single zero-blur hard offset [BoxShadow], or an empty list when
  /// [offset] is [Offset.zero].
  List<BoxShadow> hardShadow(Offset offset, {Color? color}) {
    if (offset == Offset.zero) {
      return const <BoxShadow>[];
    }
    return <BoxShadow>[
      BoxShadow(
        color: color ?? inkShadow,
        offset: offset,
        blurRadius: 0,
        spreadRadius: 0,
      ),
    ];
  }

  @override
  BrutalThemeTokens copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgSurfaceAlt,
    Color? bgAppBar,
    Color? inkPrimary,
    Color? inkMuted,
    Color? inkBorder,
    Color? inkShadow,
    Color? disabledBg,
    Color? disabledInk,
    Color? disabledBorder,
    Color? errorText,
    Color? accentYellow,
    Color? accentBlue,
    Color? accentPink,
    Color? accentGreen,
    Color? accentCoral,
    Color? dangerRed,
    Color? onAccentInk,
    Color? userItalicInk,
  }) {
    return BrutalThemeTokens(
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgSurfaceAlt: bgSurfaceAlt ?? this.bgSurfaceAlt,
      bgAppBar: bgAppBar ?? this.bgAppBar,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkMuted: inkMuted ?? this.inkMuted,
      inkBorder: inkBorder ?? this.inkBorder,
      inkShadow: inkShadow ?? this.inkShadow,
      disabledBg: disabledBg ?? this.disabledBg,
      disabledInk: disabledInk ?? this.disabledInk,
      disabledBorder: disabledBorder ?? this.disabledBorder,
      errorText: errorText ?? this.errorText,
      accentYellow: accentYellow ?? this.accentYellow,
      accentBlue: accentBlue ?? this.accentBlue,
      accentPink: accentPink ?? this.accentPink,
      accentGreen: accentGreen ?? this.accentGreen,
      accentCoral: accentCoral ?? this.accentCoral,
      dangerRed: dangerRed ?? this.dangerRed,
      onAccentInk: onAccentInk ?? this.onAccentInk,
      userItalicInk: userItalicInk ?? this.userItalicInk,
    );
  }

  @override
  BrutalThemeTokens lerp(covariant BrutalThemeTokens? other, double t) {
    if (other is! BrutalThemeTokens) {
      return this;
    }
    return BrutalThemeTokens(
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t) ?? bgCanvas,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t) ?? bgSurface,
      bgSurfaceAlt:
          Color.lerp(bgSurfaceAlt, other.bgSurfaceAlt, t) ?? bgSurfaceAlt,
      bgAppBar: Color.lerp(bgAppBar, other.bgAppBar, t) ?? bgAppBar,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t) ?? inkPrimary,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      inkBorder: Color.lerp(inkBorder, other.inkBorder, t) ?? inkBorder,
      inkShadow: Color.lerp(inkShadow, other.inkShadow, t) ?? inkShadow,
      disabledBg: Color.lerp(disabledBg, other.disabledBg, t) ?? disabledBg,
      disabledInk: Color.lerp(disabledInk, other.disabledInk, t) ?? disabledInk,
      disabledBorder:
          Color.lerp(disabledBorder, other.disabledBorder, t) ?? disabledBorder,
      errorText: Color.lerp(errorText, other.errorText, t) ?? errorText,
      accentYellow:
          Color.lerp(accentYellow, other.accentYellow, t) ?? accentYellow,
      accentBlue: Color.lerp(accentBlue, other.accentBlue, t) ?? accentBlue,
      accentPink: Color.lerp(accentPink, other.accentPink, t) ?? accentPink,
      accentGreen: Color.lerp(accentGreen, other.accentGreen, t) ?? accentGreen,
      accentCoral: Color.lerp(accentCoral, other.accentCoral, t) ?? accentCoral,
      dangerRed: Color.lerp(dangerRed, other.dangerRed, t) ?? dangerRed,
      onAccentInk: Color.lerp(onAccentInk, other.onAccentInk, t) ?? onAccentInk,
      userItalicInk:
          Color.lerp(userItalicInk, other.userItalicInk, t) ?? userItalicInk,
    );
  }
}

/// Safe lookup helper that falls back to [BrutalThemeTokens.light] /
/// [BrutalThemeTokens.dark] even inside isolated widget tests using bare
/// `MaterialApp()`.
extension BrutalThemeContext on BuildContext {
  BrutalThemeTokens get brutal {
    final theme = Theme.of(this);
    final extension = theme.extension<BrutalThemeTokens>();
    if (extension != null) {
      return extension;
    }
    return theme.brightness == Brightness.dark
        ? BrutalThemeTokens.dark
        : BrutalThemeTokens.light;
  }
}

/// Neobrutalist typographic scale matching `DESIGN.md` Section 4.2.
abstract final class BrutalTypography {
  static TextStyle displayTitle(Color color) => TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: -0.6,
    color: color,
  );

  static TextStyle appBarTitle(Color color) => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.20,
    letterSpacing: -0.4,
    color: color,
  );

  static TextStyle sectionHeader(Color color) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    height: 1.25,
    letterSpacing: 0.8,
    color: color,
  );

  static TextStyle cardTitle(Color color) => TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: -0.2,
    color: color,
  );

  static TextStyle bodyChat(Color color) => TextStyle(
    fontSize: 15.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
    letterSpacing: 0.0,
    color: color,
  );

  static TextStyle bodyDefault(Color color) => TextStyle(
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.42,
    letterSpacing: 0.0,
    color: color,
  );

  static TextStyle buttonLabel(Color color) => TextStyle(
    fontSize: 14.5,
    fontWeight: FontWeight.w800,
    height: 1.15,
    letterSpacing: 0.2,
    color: color,
  );

  static TextStyle captionMeta(Color color) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0.1,
    color: color,
  );

  static TextStyle microBadge(Color color) => TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w800,
    height: 1.10,
    letterSpacing: 0.4,
    color: color,
  );

  static TextStyle monoField(Color color) => TextStyle(
    fontFamily: 'monospace',
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    height: 1.40,
    letterSpacing: 0.0,
    color: color,
  );
}

/// An [OutlineInputBorder] that paints a crisp zero-blur hard offset shadow
/// strictly behind the input box (never overlapping helper text, error text,
/// or floating labels).
class BrutalOutlineInputBorder extends OutlineInputBorder {
  const BrutalOutlineInputBorder({
    super.borderSide = const BorderSide(
      color: Color(0xFF000000),
      width: BrutalConstants.bStandard,
    ),
    super.borderRadius = const BorderRadius.all(
      Radius.circular(BrutalConstants.rBrutal),
    ),
    super.gapPadding = 4.0,
    this.shadowOffset = BrutalConstants.sSm,
    this.shadowColor = const Color(0xFF000000),
  });

  final Offset shadowOffset;
  final Color shadowColor;

  @override
  BrutalOutlineInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
    Offset? shadowOffset,
    Color? shadowColor,
  }) {
    return BrutalOutlineInputBorder(
      borderSide: borderSide ?? this.borderSide,
      borderRadius: borderRadius ?? this.borderRadius,
      gapPadding: gapPadding ?? this.gapPadding,
      shadowOffset: shadowOffset ?? this.shadowOffset,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  @override
  BrutalOutlineInputBorder scale(double t) {
    return BrutalOutlineInputBorder(
      borderSide: borderSide.scale(t),
      borderRadius: borderRadius * t,
      gapPadding: gapPadding * t,
      shadowOffset: shadowOffset * t,
      shadowColor: shadowColor,
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is BrutalOutlineInputBorder) {
      return BrutalOutlineInputBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius:
            BorderRadius.lerp(a.borderRadius, borderRadius, t) ?? borderRadius,
        gapPadding: lerpDouble(a.gapPadding, gapPadding, t) ?? gapPadding,
        shadowOffset:
            Offset.lerp(a.shadowOffset, shadowOffset, t) ?? shadowOffset,
        shadowColor: Color.lerp(a.shadowColor, shadowColor, t) ?? shadowColor,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is BrutalOutlineInputBorder) {
      return BrutalOutlineInputBorder(
        borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        borderRadius:
            BorderRadius.lerp(borderRadius, b.borderRadius, t) ?? borderRadius,
        gapPadding: lerpDouble(gapPadding, b.gapPadding, t) ?? gapPadding,
        shadowOffset:
            Offset.lerp(shadowOffset, b.shadowOffset, t) ?? shadowOffset,
        shadowColor: Color.lerp(shadowColor, b.shadowColor, t) ?? shadowColor,
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (shadowOffset != Offset.zero) {
      final outer = borderRadius.resolve(textDirection).toRRect(rect);
      final innerPath = Path()..addRRect(outer);
      final shiftedPath = Path()..addRRect(outer.shift(shadowOffset));
      final shadowOnly = Path.combine(
        PathOperation.difference,
        shiftedPath,
        innerPath,
      );
      canvas.drawPath(
        shadowOnly,
        Paint()
          ..color = shadowColor
          ..style = PaintingStyle.fill,
      );
    }
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BrutalOutlineInputBorder &&
        super == other &&
        other.shadowOffset == shadowOffset &&
        other.shadowColor == shadowColor;
  }

  @override
  int get hashCode => Object.hash(super.hashCode, shadowOffset, shadowColor);
}

/// Factory producing complete Neobrutalist light and dark [ThemeData] for
/// `char_ai`.
abstract final class BrutalTheme {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final tokens = isDark ? BrutalThemeTokens.dark : BrutalThemeTokens.light;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accentYellow,
      onPrimary: tokens.onAccentInk,
      primaryContainer: tokens.accentBlue,
      onPrimaryContainer: tokens.onAccentInk,
      secondary: tokens.accentBlue,
      onSecondary: tokens.onAccentInk,
      secondaryContainer: tokens.accentPink,
      onSecondaryContainer: tokens.onAccentInk,
      tertiary: tokens.accentCoral,
      onTertiary: tokens.onAccentInk,
      tertiaryContainer: tokens.accentCoral,
      onTertiaryContainer: tokens.onAccentInk,
      error: tokens.dangerRed,
      onError: tokens.onAccentInk,
      errorContainer: tokens.dangerRed,
      onErrorContainer: tokens.onAccentInk,
      surface: tokens.bgCanvas,
      onSurface: tokens.inkPrimary,
      surfaceContainerLowest: tokens.bgSurface,
      surfaceContainerLow: tokens.bgSurface,
      surfaceContainer: tokens.bgSurface,
      surfaceContainerHigh: tokens.bgSurfaceAlt,
      surfaceContainerHighest: tokens.bgSurfaceAlt,
      onSurfaceVariant: tokens.inkMuted,
      outline: tokens.inkBorder,
      outlineVariant: tokens.inkBorder,
      shadow: tokens.inkShadow,
      scrim: const Color(0x88000000),
      inverseSurface: tokens.inkPrimary,
      onInverseSurface: tokens.bgCanvas,
      inversePrimary: tokens.accentYellow,
    );

    const brutalRadius = BorderRadius.all(
      Radius.circular(BrutalConstants.rBrutal),
    );

    final baseTextTheme = TextTheme(
      headlineSmall: BrutalTypography.displayTitle(tokens.inkPrimary),
      titleLarge: BrutalTypography.appBarTitle(tokens.inkPrimary),
      titleMedium: BrutalTypography.cardTitle(tokens.inkPrimary),
      titleSmall: BrutalTypography.cardTitle(tokens.inkPrimary)
          .copyWith(fontSize: 15),
      bodyLarge: BrutalTypography.bodyChat(tokens.inkPrimary),
      bodyMedium: BrutalTypography.bodyDefault(tokens.inkPrimary),
      bodySmall: BrutalTypography.captionMeta(tokens.inkMuted),
      labelLarge: BrutalTypography.buttonLabel(tokens.inkPrimary),
      labelMedium: BrutalTypography.captionMeta(tokens.inkPrimary),
      labelSmall: BrutalTypography.microBadge(tokens.inkPrimary),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.bgCanvas,
      canvasColor: tokens.bgSurface,
      dividerColor: tokens.inkBorder,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      textTheme: baseTextTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: tokens.bgAppBar,
        foregroundColor: tokens.inkPrimary,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: tokens.inkPrimary, size: 22),
        titleTextStyle: BrutalTypography.appBarTitle(tokens.inkPrimary),
        shape: Border(
          bottom: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: brutalRadius,
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return tokens.disabledBg;
          }
          return tokens.bgSurface;
        }),
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        labelStyle: BrutalTypography.bodyDefault(tokens.inkMuted)
            .copyWith(fontWeight: FontWeight.w700),
        floatingLabelStyle: BrutalTypography.captionMeta(tokens.inkPrimary)
            .copyWith(fontWeight: FontWeight.w800),
        hintStyle: BrutalTypography.bodyDefault(tokens.inkMuted)
            .copyWith(fontWeight: FontWeight.w500),
        helperStyle: BrutalTypography.captionMeta(tokens.inkMuted),
        errorStyle: BrutalTypography.captionMeta(tokens.errorText)
            .copyWith(fontWeight: FontWeight.w700),
        prefixIconColor: tokens.inkPrimary,
        suffixIconColor: tokens.inkPrimary,
        border: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
          shadowOffset: BrutalConstants.sSm,
          shadowColor: tokens.inkShadow,
        ),
        enabledBorder: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
          shadowOffset: BrutalConstants.sSm,
          shadowColor: tokens.inkShadow,
        ),
        focusedBorder: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
          shadowOffset: BrutalConstants.sMd,
          shadowColor: tokens.inkShadow,
        ),
        disabledBorder: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.disabledBorder,
            width: BrutalConstants.bStandard,
          ),
          shadowOffset: BrutalConstants.sNone,
          shadowColor: Colors.transparent,
        ),
        errorBorder: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.dangerRed,
            width: BrutalConstants.bStandard,
          ),
          shadowOffset: BrutalConstants.sMd,
          shadowColor: tokens.dangerRed,
        ),
        focusedErrorBorder: BrutalOutlineInputBorder(
          borderRadius: brutalRadius,
          borderSide: BorderSide(
            color: tokens.dangerRed,
            width: BrutalConstants.bHeavy,
          ),
          shadowOffset: BrutalConstants.sMd,
          shadowColor: tokens.dangerRed,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: tokens.accentYellow,
          foregroundColor: tokens.onAccentInk,
          disabledBackgroundColor: tokens.disabledBg,
          disabledForegroundColor: tokens.disabledInk,
          minimumSize: const Size(0, BrutalConstants.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: BrutalTypography.buttonLabel(tokens.onAccentInk),
          shape: RoundedRectangleBorder(
            borderRadius: brutalRadius,
            side: BorderSide(
              color: tokens.inkBorder,
              width: BrutalConstants.bStandard,
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          backgroundColor: tokens.bgSurface,
          foregroundColor: tokens.inkPrimary,
          disabledForegroundColor: tokens.disabledInk,
          minimumSize: const Size(0, BrutalConstants.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: BrutalTypography.buttonLabel(tokens.inkPrimary),
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
          shape: const RoundedRectangleBorder(borderRadius: brutalRadius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.inkPrimary,
          minimumSize: const Size(
            BrutalConstants.minTouchTarget,
            BrutalConstants.minTouchTarget,
          ),
          textStyle: BrutalTypography.buttonLabel(tokens.inkPrimary),
          shape: const RoundedRectangleBorder(borderRadius: brutalRadius),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll<double>(0),
          minimumSize: const WidgetStatePropertyAll<Size>(
            Size(0, BrutalConstants.minTouchTarget),
          ),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(
              color: tokens.inkBorder,
              width: BrutalConstants.bStandard,
            ),
          ),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: brutalRadius),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            BrutalTypography.buttonLabel(tokens.inkPrimary)
                .copyWith(fontSize: 13.5),
          ),
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return tokens.disabledBg;
            }
            if (states.contains(WidgetState.selected)) {
              return tokens.accentYellow;
            }
            return isDark ? tokens.bgSurfaceAlt : tokens.bgSurface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.disabled)) {
              return tokens.disabledInk;
            }
            if (states.contains(WidgetState.selected)) {
              return tokens.onAccentInk;
            }
            return tokens.inkPrimary;
          }),
          iconColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return tokens.onAccentInk;
            }
            return tokens.inkPrimary;
          }),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 0,
        color: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        textStyle: BrutalTypography.bodyDefault(tokens.inkPrimary)
            .copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: brutalRadius,
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          elevation: const WidgetStatePropertyAll<double>(0),
          backgroundColor: WidgetStatePropertyAll<Color>(tokens.bgSurface),
          surfaceTintColor: const WidgetStatePropertyAll<Color>(
            Colors.transparent,
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: brutalRadius,
              side: BorderSide(
                color: tokens.inkBorder,
                width: BrutalConstants.bStandard,
              ),
            ),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: BrutalTypography.cardTitle(tokens.inkPrimary)
            .copyWith(fontWeight: FontWeight.w800),
        contentTextStyle: BrutalTypography.bodyDefault(tokens.inkPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: brutalRadius,
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        backgroundColor: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: tokens.inkBorder,
        dragHandleSize: const Size(44, 5),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(BrutalConstants.rSheetTop),
          ),
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: tokens.accentGreen,
        contentTextStyle: BrutalTypography.bodyDefault(tokens.onAccentInk)
            .copyWith(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: brutalRadius,
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bStandard,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.inkBorder,
        thickness: BrutalConstants.bStandard,
        space: BrutalConstants.bStandard,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        highlightElevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        backgroundColor: tokens.accentYellow,
        foregroundColor: tokens.onAccentInk,
        extendedTextStyle: BrutalTypography.buttonLabel(tokens.onAccentInk),
        shape: StadiumBorder(
          side: BorderSide(
            color: tokens.inkBorder,
            width: BrutalConstants.bHeavy,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.inkPrimary,
      ),
    );
  }
}
