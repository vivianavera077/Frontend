import 'package:material_ui/material_ui.dart';

/// Tokens de color de la identidad «Mesa de estilo viva».
///
/// La paleta base es obligatoria y no se «mejora» con saturación. Los tonos
/// derivados sirven para jerarquía, pero nunca reducen el contraste de texto.
class StyleMateColors {
  const StyleMateColors._();

  // Paleta base exacta.
  static const Color smPrimary = Color(0xFF8B5CF6);
  static const Color smLavender = Color(0xFFF4E8FF);
  static const Color smGold = Color(0xFFD4AF37);
  static const Color smPink = Color(0xFFF472B6);
  static const Color smWhite = Color(0xFFFFFFFF);
  static const Color smDeepPurple = Color(0xFF42216B);

  // Superficies y texto.
  static const Color background = smWhite;
  static const Color surface = smWhite;
  static const Color surfaceVariant = smLavender;
  static const Color surfaceSubtle = Color(0xFFF8F5FC);
  static const Color surfaceEditorial = Color(0xFFFDFBFF);
  static const Color surfaceInverse = smDeepPurple;
  static const Color textPrimary = smDeepPurple;
  static const Color textSecondary = Color(0xFF625274);
  static const Color textTertiary = Color(0xFF7A7480);
  static const Color onPrimary = smWhite;
  static const Color onAccent = smDeepPurple;
  static const Color selection = smLavender;
  static const Color selectionBorder = smPrimary;
  static const Color focus = smDeepPurple;
  static const Color line = Color(0xFFD6C6FC);
  static const Color cardBorder = Color(0xFFF4E8FF);
  static const Color scrim = Color(0x9942216B);

  // Acciones. TASK-106: el morado tierno del FAB (0xFFB39DDB) es el color
  // principal de todos los botones; el texto va en morado profundo por
  // contraste. Los chips de catálogo usan el tono secundario (lavanda suave).
  static const Color actionPrimary = Color(0xFFB39DDB);
  static const Color onActionPrimary = smDeepPurple;
  static const Color actionSecondary = smWhite;
  static const Color onActionSecondary = smDeepPurple;
  static const Color actionSecondaryBorder = smPrimary;
  static const Color contextual = smGold;
  static const Color onContextual = smDeepPurple;
  static const Color contextualAlt = smPink;
  static const Color onContextualAlt = smDeepPurple;
  static const Color disabled = Color(0xFFF8F5FC);
  static const Color disabledText = textSecondary;
  static const Color disabledBorder = line;
  static const Color destructive = Color(0xFFA33A3A);
  static const Color onDestructive = smWhite;
  static const Color destructiveSurface = Color(0xFFFDECEC);

  // Disponibilidad y estados, siempre reforzados por texto e icono.
  static const Color available = Color(0xFFE8F5E9);
  static const Color onAvailable = Color(0xFF1E4D2B);
  static const Color laundry = Color(0xFFE3F2FD);
  static const Color onLaundry = Color(0xFF154A75);
  static const Color borrowed = smLavender;
  static const Color onBorrowed = smDeepPurple;
  static const Color seasonal = Color(0xFFFFF4D6);
  static const Color onSeasonal = Color(0xFF5C4300);
  static const Color archived = surfaceSubtle;
  static const Color onArchived = textSecondary;
  static const Color success = Color(0xFFE8F5E9);
  static const Color onSuccess = Color(0xFF1E4D2B);
  static const Color warning = Color(0xFFFFF4D6);
  static const Color onWarning = Color(0xFF5C4300);
  static const Color error = destructiveSurface;
  static const Color onError = destructive;
  static const Color info = Color(0xFFE3F2FD);
  static const Color onInfo = Color(0xFF154A75);
}
