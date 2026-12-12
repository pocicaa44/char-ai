import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/brutal_theme.dart';

/// Haptic intensity triggered by tactile Neobrutalist controls.
enum BrutalHaptic { none, selection, light, medium }

/// Visual tone presets for [BrutalButton].
enum BrutalButtonVariant { primary, secondary, surface, danger }

void _triggerHaptic(BrutalHaptic haptic) {
  switch (haptic) {
    case BrutalHaptic.none:
      return;
    case BrutalHaptic.selection:
      HapticFeedback.selectionClick();
    case BrutalHaptic.light:
      HapticFeedback.lightImpact();
    case BrutalHaptic.medium:
      HapticFeedback.mediumImpact();
  }
}

/// Static opaque Neobrutalist container with crisp solid border and zero-blur
/// hard directional shadow.
class BrutalSurface extends StatelessWidget {
  const BrutalSurface({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.shadowColor,
    this.borderWidth = BrutalConstants.bStandard,
    this.borderRadius,
    this.shadowOffset = BrutalConstants.sMd,
    this.padding,
    this.margin,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final Color? shadowColor;
  final double borderWidth;
  final BorderRadiusGeometry? borderRadius;
  final Offset shadowOffset;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final resolvedRadius =
        borderRadius ?? BorderRadius.circular(BrutalConstants.rBrutal);

    final box = Container(
      padding: padding,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: color ?? tokens.bgSurface,
        borderRadius: resolvedRadius,
        border: Border.all(
          color: borderColor ?? tokens.inkBorder,
          width: borderWidth,
        ),
        boxShadow: tokens.hardShadow(shadowOffset, color: shadowColor),
      ),
      child: child,
    );

    if (margin != null) {
      return Padding(padding: margin!, child: box);
    }
    return box;
  }
}

/// Tactile Neobrutalist touch wrapper that shifts `(+dx, +dy)` directly into
/// its hard shadow on tap-down, with reduced-motion and disabled-state support.
class BrutalPressable extends StatefulWidget {
  const BrutalPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.fillColor,
    this.disabledFillColor,
    this.borderColor,
    this.shadowColor,
    this.borderWidth = BrutalConstants.bStandard,
    this.borderRadius,
    this.shadowOffset = BrutalConstants.sMd,
    this.padding,
    this.minHeight,
    this.minWidth,
    this.haptic = BrutalHaptic.light,
    this.tooltip,
    this.semanticLabel,
    this.reserveShadowSpace = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? fillColor;
  final Color? disabledFillColor;
  final Color? borderColor;
  final Color? shadowColor;
  final double borderWidth;
  final BorderRadiusGeometry? borderRadius;
  final Offset shadowOffset;
  final EdgeInsetsGeometry? padding;
  final double? minHeight;
  final double? minWidth;
  final BrutalHaptic haptic;
  final String? tooltip;
  final String? semanticLabel;
  final bool reserveShadowSpace;

  @override
  State<BrutalPressable> createState() => _BrutalPressableState();
}

class _BrutalPressableState extends State<BrutalPressable> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed != value) {
      setState(() {
        _isPressed = value;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final enabled = widget.onTap != null;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final resolvedRadius =
        widget.borderRadius ?? BorderRadius.circular(BrutalConstants.rBrutal);

    final effectiveShadow = (!enabled || _isPressed)
        ? BrutalConstants.sNone
        : widget.shadowOffset;

    final dx = !enabled
        ? (widget.shadowOffset.dx > 0 ? 2.0 : 0.0)
        : (_isPressed ? widget.shadowOffset.dx : 0.0);
    final dy = !enabled
        ? (widget.shadowOffset.dy > 0 ? 2.0 : 0.0)
        : (_isPressed ? widget.shadowOffset.dy : 0.0);

    final effectiveFill = enabled
        ? (widget.fillColor ?? tokens.bgSurface)
        : (widget.disabledFillColor ?? tokens.disabledBg);
    final effectiveBorder = enabled
        ? (widget.borderColor ?? tokens.inkBorder)
        : tokens.disabledBorder;

    Widget content = AnimatedContainer(
      duration: disableAnimations
          ? Duration.zero
          : BrutalConstants.pressDuration,
      curve: BrutalConstants.pressCurve,
      constraints: BoxConstraints(
        minHeight: widget.minHeight ?? 0,
        minWidth: widget.minWidth ?? 0,
      ),
      padding: widget.padding,
      transform: Matrix4.translationValues(dx, dy, 0),
      decoration: BoxDecoration(
        color: effectiveFill,
        borderRadius: resolvedRadius,
        border: Border.all(color: effectiveBorder, width: widget.borderWidth),
        boxShadow: tokens.hardShadow(
          effectiveShadow,
          color: widget.shadowColor,
        ),
      ),
      child: widget.child,
    );

    if (widget.reserveShadowSpace && widget.shadowOffset != Offset.zero) {
      content = Padding(
        padding: EdgeInsets.only(
          right: widget.shadowOffset.dx,
          bottom: widget.shadowOffset.dy,
        ),
        child: content,
      );
    }

    content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: enabled
          ? () {
              _triggerHaptic(widget.haptic);
              widget.onTap?.call();
            }
          : null,
      child: content,
    );

    content = Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.tooltip,
      child: content,
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      content = Tooltip(message: widget.tooltip!, child: content);
    }

    return content;
  }
}

/// High-contrast Neobrutalist button supporting icons, loading spinners,
/// full-width or intrinsic sizing, and bilingual text resilience.
class BrutalButton extends StatelessWidget {
  const BrutalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = BrutalButtonVariant.primary,
    this.isLoading = false,
    this.expand = false,
    this.compact = false,
    this.haptic,
    this.shadowOffset,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final BrutalButtonVariant variant;
  final bool isLoading;
  final bool expand;
  final bool compact;
  final BrutalHaptic? haptic;
  final Offset? shadowOffset;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final enabled = onPressed != null && !isLoading;

    final Color fillColor = switch (variant) {
      BrutalButtonVariant.primary => tokens.accentYellow,
      BrutalButtonVariant.secondary => tokens.accentBlue,
      BrutalButtonVariant.surface => tokens.bgSurface,
      BrutalButtonVariant.danger => tokens.dangerRed,
    };

    final Color fgColor = !enabled
        ? tokens.disabledInk
        : switch (variant) {
            BrutalButtonVariant.primary ||
            BrutalButtonVariant.secondary ||
            BrutalButtonVariant.danger => tokens.onAccentInk,
            BrutalButtonVariant.surface => tokens.inkPrimary,
          };

    final effectiveHaptic =
        haptic ??
        (variant == BrutalButtonVariant.danger
            ? BrutalHaptic.medium
            : BrutalHaptic.light);

    final effectiveShadow =
        shadowOffset ?? (compact ? BrutalConstants.sSm : BrutalConstants.sMd);

    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: BrutalTypography.buttonLabel(fgColor)
          .copyWith(fontSize: compact ? 13 : 14.5),
    );

    final rowContent = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (isLoading) ...<Widget>[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: fgColor),
          ),
          const SizedBox(width: 8),
        ] else if (icon != null) ...<Widget>[
          Icon(icon, size: compact ? 16 : 19, color: fgColor),
          const SizedBox(width: 8),
        ],
        if (expand) Flexible(child: labelWidget) else labelWidget,
      ],
    );

    final button = BrutalPressable(
      onTap: enabled ? onPressed : null,
      fillColor: fillColor,
      borderWidth: compact ? BrutalConstants.bMicro : BrutalConstants.bStandard,
      shadowOffset: effectiveShadow,
      haptic: effectiveHaptic,
      minHeight: compact ? 36 : BrutalConstants.minTouchTarget,
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
          : const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: rowContent,
    );

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

/// Square Neobrutalist icon button guaranteeing a `48 x 48 dp` minimum Android
/// tap target around a crisp `40 x 40 dp` bordered box.
class BrutalIconButton extends StatelessWidget {
  const BrutalIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.fillColor,
    this.iconColor,
    this.shadowOffset = BrutalConstants.sSm,
    this.haptic = BrutalHaptic.selection,
    this.boxSize = 40,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? fillColor;
  final Color? iconColor;
  final Offset shadowOffset;
  final BrutalHaptic haptic;
  final double boxSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final enabled = onPressed != null;
    final resolvedFill = fillColor ?? tokens.bgSurface;
    final resolvedIconColor = !enabled
        ? tokens.disabledInk
        : (iconColor ?? tokens.inkPrimary);

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: BrutalConstants.minTouchTarget,
        minHeight: BrutalConstants.minTouchTarget,
      ),
      child: Center(
        child: BrutalPressable(
          onTap: onPressed,
          tooltip: tooltip,
          fillColor: resolvedFill,
          shadowOffset: shadowOffset,
          haptic: haptic,
          minWidth: boxSize,
          minHeight: boxSize,
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: boxSize,
            height: boxSize,
            child: Center(
              child: Icon(icon, size: iconSize, color: resolvedIconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill-shaped Extended Neobrutalist FAB (`accentYellow` by default, `2.5 dp`
/// border, `sLg (6, 6)` hard shadow, press-down physics).
class BrutalFab extends StatelessWidget {
  const BrutalFab({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.fillColor,
    this.foregroundColor,
    this.shadowOffset = BrutalConstants.sLg,
    this.borderWidth = BrutalConstants.bHeavy,
    this.minHeight = 52,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? fillColor;
  final Color? foregroundColor;
  final Offset shadowOffset;
  final double borderWidth;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final resolvedFg = foregroundColor ?? tokens.onAccentInk;
    return BrutalPressable(
      onTap: onPressed,
      fillColor: fillColor ?? tokens.accentYellow,
      borderWidth: borderWidth,
      borderRadius: BorderRadius.circular(BrutalConstants.rPill),
      shadowOffset: shadowOffset,
      haptic: BrutalHaptic.light,
      minHeight: minHeight,
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 22, color: resolvedFg),
          const SizedBox(width: 8),
          Text(label, style: BrutalTypography.buttonLabel(resolvedFg)),
        ],
      ),
    );
  }
}

/// Compact solid badge pill (`EN` / `ID` / status chips) with `1.5 dp` border.
class BrutalBadge extends StatelessWidget {
  const BrutalBadge({
    super.key,
    required this.label,
    this.fillColor,
    this.textColor,
    this.borderRadius = BrutalConstants.rTag,
  });

  final String label;
  final Color? fillColor;
  final Color? textColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: fillColor ?? tokens.accentBlue,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: tokens.inkBorder,
          width: BrutalConstants.bMicro,
        ),
      ),
      child: Text(
        label,
        style: BrutalTypography.microBadge(textColor ?? tokens.onAccentInk),
      ),
    );
  }
}

/// Chunked Neobrutalist form section header with accent tag and `2.0 dp` rule.
class BrutalSectionHeader extends StatelessWidget {
  const BrutalSectionHeader({
    super.key,
    required this.title,
    required this.accentColor,
  });

  final String title;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(BrutalConstants.rTag),
            border: Border.all(
              color: tokens.inkBorder,
              width: BrutalConstants.bMicro,
            ),
            boxShadow: tokens.hardShadow(BrutalConstants.sSm),
          ),
          child: Text(
            title.toUpperCase(),
            style: BrutalTypography.sectionHeader(tokens.onAccentInk),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: BrutalConstants.bStandard,
            color: tokens.inkBorder,
          ),
        ),
      ],
    );
  }
}

/// Sticky bottom action bar (`bgAppBar` + `2.5 dp` top ink rule + `SafeArea`).
class BrutalBottomBar extends StatelessWidget {
  const BrutalBottomBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    return SafeArea(
      top: false,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: tokens.bgAppBar,
          border: Border(
            top: BorderSide(
              color: tokens.inkBorder,
              width: BrutalConstants.bHeavy,
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Neobrutalist modal confirmation dialog with `2.5 dp` border and `sLg (6, 6)`
/// hard offset shadow.
class BrutalDialog extends StatelessWidget {
  const BrutalDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.accentHeaderColor,
  });

  final String title;
  final String content;
  final List<Widget> actions;
  final Color? accentHeaderColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.brutal;
    final innerRadius = BorderRadius.circular(
      BrutalConstants.rBrutal - BrutalConstants.bHeavy,
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: BrutalSurface(
          borderWidth: BrutalConstants.bHeavy,
          shadowOffset: BrutalConstants.sLg,
          child: ClipRRect(
            borderRadius: innerRadius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                  decoration: BoxDecoration(
                    color: accentHeaderColor ?? tokens.accentYellow,
                    border: Border(
                      bottom: BorderSide(
                        color: tokens.inkBorder,
                        width: BrutalConstants.bStandard,
                      ),
                    ),
                  ),
                  child: Text(
                    title,
                    style: BrutalTypography.cardTitle(tokens.onAccentInk)
                        .copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          content,
                          style: BrutalTypography.bodyDefault(
                            tokens.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.end,
                          children: actions,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a floating Neobrutalist `SnackBar` with solid fill (`accentGreen` for
/// success/info, `dangerRed` for errors), `#000000` ink, `2.0 dp` border, and
/// `sMd (4, 4)` zero-blur shadow.
void showBrutalSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final tokens = context.brutal;
  final fill = isError ? tokens.dangerRed : tokens.accentGreen;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.all(16),
        content: Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 4),
          child: BrutalSurface(
            color: fill,
            shadowOffset: BrutalConstants.sMd,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Icon(
                  isError ? Icons.error_rounded : Icons.check_circle_rounded,
                  size: 20,
                  color: tokens.onAccentInk,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: BrutalTypography.bodyDefault(tokens.onAccentInk)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
}
