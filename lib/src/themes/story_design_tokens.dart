import 'package:flutter/material.dart';
import '../core/models/config.dart';

/// Surface depth tier for matte translucent blurred surfaces.
enum GlassTier { thin, regular, thick, light, azure }

/// Shared matte translucent design tokens for Story Editor.
abstract final class StoryDesignTokens {
  // Surfaces (cool-neutral obsidian dark room)
  static const Color voidBlack = Color(0xFF050507);
  static const Color obsidian = Color(0xFF0A0A0D);
  static const Color carbon = Color(0xFF111116);
  static const Color elevated = Color(0xFF151519); // Solid reduced-transparency fallback
  static const Color graphite = Color(0xFF1C1C22);
  static const Color slate = Color(0xFF282830);
  static const Color glass = Color(0x99141418); // ~60% matte charcoal
  static const Color glassStrong = Color(0xCC121216); // ~80% matte dark sheet
  static const Color scrim = Color(0x8A07070A); // ~54% modal/edit scrim

  // Inks
  static const Color inkPrimary = Color(0xFFFFFFFF);
  static const Color inkSecondary = Color(0xFFC4C4CC);
  static const Color inkMuted = Color(0xFF8E8E98);
  static const Color inkInverse = Color(0xFF09090C);

  // Single locked primary accent (iOS System Azure)
  static const Color azure = Color(0xFF0A84FF);
  static const Color azureGlow = Color(0xFF409CFF);
  static const Color azureSoft = Color(0xFF0A2542);

  // Semantic colors (never used as competing UI accents)
  static const Color friends = Color(0xFF30D158);
  static const Color trimPink = Color(0xFFFF375F);
  static const Color amber = Color(0xFFFFD60A);
  static const Color amberHover = Color(0xFFFFE14D);
  static const Color amberSoft = Color(0xFF332A06);
  static const Color danger = Color(0xFFFF453A);
  static const Color dangerSoft = Color(0xFF450A0A);
  static const Color guide = Color(0xFF409CFF);
  static const Color guideSoft = Color(0xFF0A2542);
  static const Color success = Color(0xFF30D158);

  // Rounded corner radii
  static const double radiusDevice = 46;
  static const double radiusSheet = 32;
  static const double radiusCard = 24;
  static const double radiusTile = 18;
  static const double radiusControl = 16;
  static const double radiusPill = 999;

  // Spacing scale
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double space2xl = 32;

  // Motion tokens
  static const Duration motionMicro = Duration(milliseconds: 110);
  static const Duration motionStandard = Duration(milliseconds: 240);
  static const Duration motionEmphasis = Duration(milliseconds: 350);
  static const Curve curveStandard = Curves.easeOutCubic;
  static const Curve curveSheet = Cubic(0.32, 0.72, 0.0, 1.0);
  static const Curve curveSpring = Curves.easeOutBack;
  static const Curve curveEmphasis = Curves.easeInOutCubicEmphasized;

  static const double glassBlurSigma = 22;
  static const String uiFont = 'Inter';
  static const String monoFont = 'Inter';
  static const String fontPackage = 'story_editor';

  static String? _hostFontFamily;

  static const Set<String> _platformDefaultFonts = {
    'Roboto',
    '.SF UI Text',
    '.SF Pro Text',
    '.SF Pro Display',
    '.AppleSystemUIFont',
    'Segoe UI',
  };

  /// Captures the host app's explicit default font if set; otherwise leaves
  /// bundled `Inter` active across the package.
  static void syncFromContext(BuildContext context) {
    final configFont = StoryEditorConfig.instance.defaultFontFamily;
    if (configFont != null && configFont.isNotEmpty) {
      _hostFontFamily = configFont;
      return;
    }
    final themeFont = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    _hostFontFamily = (themeFont != null &&
            themeFont.isNotEmpty &&
            !_platformDefaultFonts.contains(themeFont))
        ? themeFont
        : null;
  }

  static String get resolvedFontFamily => _hostFontFamily ?? uiFont;
  static String? get resolvedFontPackage => _hostFontFamily == null ? fontPackage : null;

  static double blurSigmaFor(GlassTier tier) => switch (tier) {
        GlassTier.thin => 16,
        GlassTier.regular => 22,
        GlassTier.thick => 28,
        GlassTier.light => 14,
        GlassTier.azure => 14,
      };

  /// Flat solid translucent fill per surface tier (no glossy gradients).
  static Color glassColor(GlassTier tier) => switch (tier) {
        GlassTier.thin => const Color(0x6B141418), // ~42%
        GlassTier.regular => const Color(0x99141418), // ~60%
        GlassTier.thick => const Color(0xCC121216), // ~80%
        GlassTier.light => const Color(0xEBFFFFFF), // ~92%
        GlassTier.azure => const Color(0xF20A84FF), // ~95%
      };

  static Color glassRimColor(GlassTier tier) => switch (tier) {
        GlassTier.thin => Colors.white.withValues(alpha: 0.08),
        GlassTier.regular => Colors.white.withValues(alpha: 0.09),
        GlassTier.thick => Colors.white.withValues(alpha: 0.10),
        GlassTier.light => Colors.transparent,
        GlassTier.azure => Colors.transparent,
      };

  static List<BoxShadow> glassShadows(GlassTier tier) => const [];

  static Border hairlineBorder([double alpha = 0.09]) =>
      Border.all(color: Colors.white.withValues(alpha: alpha), width: 1);

  static BorderSide hairlineSide([double alpha = 0.09]) =>
      BorderSide(color: Colors.white.withValues(alpha: alpha), width: 1);

  static TextStyle uiStyle(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color color = inkPrimary,
    double letterSpacing = 0,
    double? height,
  }) {
    return TextStyle(
      fontFamily: resolvedFontFamily,
      package: resolvedFontPackage,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: TextDecoration.none,
    );
  }

  static TextStyle monoStyle(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color color = inkSecondary,
    double letterSpacing = 0.2,
    double? height,
  }) {
    return TextStyle(
      fontFamily: resolvedFontFamily,
      package: resolvedFontPackage,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: TextDecoration.none,
    );
  }
}
