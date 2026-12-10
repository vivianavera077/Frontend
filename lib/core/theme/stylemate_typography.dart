import 'package:material_ui/material_ui.dart';

/// Escala editorial funcional.
///
/// `fontDisplay` es Playfair Display (TASK-177), empaquetada en el APK desde
/// `assets/fonts` y declarada en `pubspec.yaml`; no se descarga en tiempo de
/// ejecución. `fontBody` sigue siendo Roboto del sistema. El escalado de
/// Android se aplica siempre por encima; nunca se fija a 1.0.
class StyleMateTypography {
  const StyleMateTypography._();

  static const String fontDisplay = 'PlayfairDisplay';
  static const String fontBody = 'Roboto';
  static const List<String> fontFamilyFallback = <String>[
    'Roboto',
    'Arial',
    'sans-serif',
    'serif',
  ];

  static const TextStyle typeDisplayXL = TextStyle(
    fontFamily: fontDisplay,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 40,
    height: 46 / 40,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeDisplayL = TextStyle(
    fontFamily: fontDisplay,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 34,
    height: 40 / 34,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeDisplayM = TextStyle(
    fontFamily: fontDisplay,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeHeadline = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 24,
    height: 30 / 24,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeTitle = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeSubtitle = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 18,
    height: 26 / 18,
    fontWeight: FontWeight.w500,
  );
  static const TextStyle typeBodyL = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 18,
    height: 26 / 18,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle typeBody = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle typeLabel = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
  );
  static const TextStyle typeButton = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
  );
  static const TextStyle typeCaption = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle typeStat = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 32,
    height: 38 / 32,
    fontWeight: FontWeight.w600,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
  static const TextStyle typeLegal = TextStyle(
    fontFamily: fontBody,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
  );
}
