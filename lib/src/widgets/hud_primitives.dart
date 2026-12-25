import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/models/editor_extensions.dart';
import '../themes/story_design_tokens.dart';

/// Matte translucent surface with backdrop blur and quiet hairline border.
/// Falls back to a solid elevated surface when high contrast is enabled.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final GlassTier tier;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final bool useBlur;
  final bool showShadow;
  final Color? overrideColor;
  final Color? overrideBorderColor;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.tier = GlassTier.regular,
    this.borderRadius = StoryDesignTokens.radiusCard,
    this.customBorderRadius,
    this.padding,
    this.width,
    this.height,
    this.useBlur = true,
    this.showShadow = false,
    this.overrideColor,
    this.overrideBorderColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = StoryThemeData.of(context);
    final radius = customBorderRadius ?? BorderRadius.circular(borderRadius);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final applyBlur = useBlur && !highContrast;
    final rimColor = overrideBorderColor ?? StoryDesignTokens.glassRimColor(tier);
    final fillColor = overrideColor ??
        (highContrast
            ? theme.elevatedSurface
            : (tier == GlassTier.azure
                ? theme.primaryAccent
                : StoryDesignTokens.glassColor(tier)));

    Widget inner = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
        border: rimColor.a > 0 ? Border.all(color: rimColor, width: 1) : null,
      ),
      child: child,
    );

    if (applyBlur) {
      final sigma = tier == GlassTier.thick
          ? theme.blurSigma
          : StoryDesignTokens.blurSigmaFor(tier);
      inner = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: inner,
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: inner,
    );
  }
}

/// Tactile Liquid Glass circular HUD button (40–44px touch target).
class GlassCircleButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color iconColor;
  final Color? backgroundColor;
  final Color? borderColor;
  final GlassTier tier;
  final double size;
  final double iconSize;
  final bool useBlur;

  const GlassCircleButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.iconColor = StoryDesignTokens.inkPrimary,
    this.backgroundColor,
    this.borderColor,
    this.tier = GlassTier.regular,
    this.size = 42,
    this.iconSize = 18,
    this.useBlur = true,
  });

  @override
  State<GlassCircleButton> createState() => _GlassCircleButtonState();
}

class _GlassCircleButtonState extends State<GlassCircleButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onPressed == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = StoryThemeData.of(context);
    final enabled = widget.onPressed != null;
    final fg = enabled
        ? (widget.tier == GlassTier.light && widget.iconColor == StoryDesignTokens.inkPrimary
            ? StoryDesignTokens.inkInverse
            : widget.iconColor)
        : theme.inkMuted;
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final applyBlur = widget.useBlur && !highContrast;
    final sigma = widget.tier == GlassTier.thick
        ? theme.blurSigma
        : StoryDesignTokens.blurSigmaFor(widget.tier);
    final rimColor = widget.borderColor ?? StoryDesignTokens.glassRimColor(widget.tier);
    final fillColor = widget.backgroundColor ??
        (!enabled
            ? theme.elevatedSurface.withValues(alpha: 0.65)
            : (highContrast
                ? theme.elevatedSurface
                : (widget.tier == GlassTier.azure
                    ? theme.primaryAccent
                    : StoryDesignTokens.glassColor(widget.tier))));

    Widget button = TweenAnimationBuilder<double>(
      tween: Tween(end: _pressed ? 0.94 : 1.0),
      duration: StoryDesignTokens.motionMicro,
      curve: StoryDesignTokens.curveStandard,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: ClipOval(
        child: _maybeBlur(
          enabled: applyBlur,
          sigma: sigma,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: fillColor,
              shape: BoxShape.circle,
              border: rimColor.a > 0 ? Border.all(color: rimColor, width: 1) : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled
                    ? () {
                        HapticFeedback.selectionClick();
                        widget.onPressed!();
                      }
                    : null,
                onHighlightChanged: _setPressed,
                customBorder: const CircleBorder(),
                child: Icon(widget.icon, color: fg, size: widget.iconSize),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Primary (glossy iOS Azure) or frosted Liquid Glass pill button.
class GlassPillButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool mono;
  final GlassTier? tier;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double height;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const GlassPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.primary = false,
    this.mono = false,
    this.tier,
    this.backgroundColor,
    this.foregroundColor,
    this.height = 46,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.fontSize = 13.5,
  });

  @override
  State<GlassPillButton> createState() => _GlassPillButtonState();
}

class _GlassPillButtonState extends State<GlassPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final resolvedTier = widget.tier ?? (widget.primary ? GlassTier.azure : GlassTier.regular);
    final fg = widget.foregroundColor ??
        (resolvedTier == GlassTier.light
            ? StoryDesignTokens.inkInverse
            : StoryDesignTokens.inkPrimary);
    final textStyle = widget.mono
        ? StoryDesignTokens.monoStyle(widget.fontSize, color: fg, weight: FontWeight.w600)
        : StoryDesignTokens.uiStyle(widget.fontSize, color: fg, weight: FontWeight.w600);

    return TweenAnimationBuilder<double>(
      tween: Tween(end: _pressed ? 0.96 : 1.0),
      duration: StoryDesignTokens.motionMicro,
      curve: StoryDesignTokens.curveStandard,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: LiquidGlassSurface(
        tier: resolvedTier,
        borderRadius: StoryDesignTokens.radiusPill,
        height: widget.height,
        overrideColor: widget.backgroundColor,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    widget.onPressed!();
                  },
            onHighlightChanged: (v) {
              if (_pressed != v) setState(() => _pressed = v);
            },
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
            child: Padding(
              padding: widget.padding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: widget.fontSize + 3, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Text(widget.label, style: textStyle, maxLines: 1, softWrap: false),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Matte translucent modal sheet with background blur.
class StoryModalSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const StoryModalSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 20),
  });

  @override
  Widget build(BuildContext context) {
    final theme = StoryThemeData.of(context);
    final topRadius = BorderRadius.vertical(
      top: Radius.circular(theme.sheetRadius),
    );
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;

    return ClipRRect(
      borderRadius: topRadius,
      child: _maybeBlur(
        enabled: !highContrast,
        sigma: theme.blurSigma,
        child: Container(
          decoration: BoxDecoration(
            color: highContrast
                ? theme.elevatedSurface
                : theme.sheetBackground,
            borderRadius: topRadius,
            border: StoryDesignTokens.hairlineBorder(0.10),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: padding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp animated iOS Azure toggle switch (kept as `AmberToggle` for compatibility).
class AmberToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const AmberToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = StoryThemeData.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: StoryDesignTokens.motionMicro,
        curve: StoryDesignTokens.curveStandard,
        width: 50,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? theme.primaryAccent : StoryDesignTokens.slate,
          borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
          border: value ? null : StoryDesignTokens.hairlineBorder(0.14),
        ),
        child: AnimatedAlign(
          duration: StoryDesignTokens.motionStandard,
          curve: StoryDesignTokens.curveSpring,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _maybeBlur({required bool enabled, required double sigma, required Widget child}) {
  if (!enabled) return child;
  return BackdropFilter(
    filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    child: child,
  );
}
