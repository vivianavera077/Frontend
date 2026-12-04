/// Escala de espaciado, radios, sombras y objetivos táctiles.
class StyleMateSpacing {
  const StyleMateSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double section = 32;
  static const double hero = 40;
  static const double max = 48;

  // Nombres explícitos `smSpacing.*` de la especificación.
  static const double smSpacingXs = 4;
  static const double smSpacingSm = 8;
  static const double smSpacingMd = 12;
  static const double smSpacingLg = 16;
  static const double smSpacingXl = 20;
  static const double smSpacingXxl = 24;
  static const double smSpacingSection = 32;
  static const double smSpacingHero = 40;
  static const double smSpacingMax = 48;

  static const double screenPadding = 16;
  static const double cardPadding = 16;
  static const double minTapTarget = 48;
  static const double primaryTarget = 56;
  static const double targetMin = 48;
  static const double targetPrimary = 56;
  static const double smTargetMin = 48;
  static const double smTargetPrimary = 56;

  static const double radiusSmall = 8;
  static const double radiusMedium = 12;
  static const double radiusLarge = 16;
  static const double radiusXl = 20;
  static const double radiusHero = 24;
  static const double radiusFull = 999;
  static const double smRadiusSmall = 8;
  static const double smRadiusMedium = 12;
  static const double smRadiusLarge = 16;
  static const double smRadiusXl = 20;
  static const double smRadiusHero = 24;
  static const double smRadiusFull = 999;

  static const double border = 1;
  static const double focus = 2;
  static const double smBorder = 1;
  static const double smFocus = 2;

  /// Tokens con los nombres originales `smSpacing`, `smRadius`, `smShadow`.
  static const StyleMateSpacingTokens smSpacing = StyleMateSpacingTokens(
    xs: 4,
    sm: 8,
    md: 12,
    lg: 16,
    xl: 20,
    xxl: 24,
    section: 32,
    hero: 40,
    max: 48,
  );
  static const StyleMateRadiusTokens smRadius = StyleMateRadiusTokens();
  static const StyleMateShadowTokens smShadow = StyleMateShadowTokens();
}

class StyleMateSpacingTokens {
  const StyleMateSpacingTokens({
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
    required this.xxl,
    required this.section,
    required this.hero,
    required this.max,
  });

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double xxl;
  final double section;
  final double hero;
  final double max;
}

class StyleMateRadiusTokens {
  const StyleMateRadiusTokens();

  final double small = 8;
  final double medium = 12;
  final double large = 16;
  final double xl = 20;
  final double hero = 24;
  final double full = 999;
}

class StyleMateShadowTokens {
  const StyleMateShadowTokens();

  final int none = 0;
  final int subtle = 1;
  final int sheet = 2;
}
