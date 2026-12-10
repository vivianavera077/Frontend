import 'package:material_ui/material_ui.dart';

/// Tokens de color de la identidad «Mesa de estilo viva».
///
/// La paleta base es obligatoria y no se «mejora» con saturación. Los tonos
/// derivados sirven para jerarquía, pero nunca reducen el contraste de texto.
class StyleMateColors {
  const StyleMateColors._();

  // Paleta base Old Money (TASK-195). Se conservan los nombres públicos.
  static const Color smPrimary = Color(0xFF3E2723);
  static const Color smLavender = Color(0xFFEFE4D3);
  static const Color smGold = Color(0xFFC8A97E);
  static const Color smPink = Color(0xFFB08968);
  static const Color smWhite = Color(0xFFFFFFFF);
  static const Color smDeepPurple = Color(0xFF2C2C2C);

  // Superficies y texto.
  static const Color background = Color(0xFFFDFBF7);
  static const Color surface = Color(0xFFFDFBF7);
  static const Color surfaceVariant = Color(0xFFF3EEE5);
  static const Color surfaceSubtle = Color(0xFFF9F6F0);
  static const Color surfaceEditorial = Color(0xFFFDFBF7);
  static const Color surfaceInverse = smDeepPurple;
  static const Color textPrimary = smDeepPurple;
  static const Color textSecondary = Color(0xFF6B6459);
  // TASK-195: ORQ ajustó textTertiary de #8A8378 a #6B6459 para alcanzar AA
  // sobre crema (5.66:1); por eso coincide con textSecondary.
  static const Color textTertiary = Color(0xFF6B6459);
  static const Color onPrimary = smWhite;
  static const Color onAccent = smDeepPurple;
  static const Color selection = Color(0xFFF3EEE5);
  static const Color selectionBorder = smPrimary;
  static const Color focus = smPrimary;
  static const Color line = Color(0xFFE4D9C6);
  static const Color cardBorder = Color(0xFFE4D9C6);
  static const Color scrim = Color(0x993E2723);

  // Acciones (TASK-195: acentos Old Money; los botones usan dorado con tinta).
  static const Color actionPrimary = Color(0xFFC8A97E);
  static const Color onActionPrimary = Color(0xFF2C2C2C);
  static const Color actionSecondary = smWhite;
  static const Color onActionSecondary = smDeepPurple;
  static const Color actionSecondaryBorder = smPrimary;
  static const Color contextual = smGold;
  static const Color onContextual = smDeepPurple;
  static const Color contextualAlt = smPink;
  // #1F1F1F en vez de #2C2C2C: sobre smPink sube de 4.41 a 5.20:1 (AA).
  static const Color onContextualAlt = Color(0xFF1F1F1F);
  static const Color disabled = Color(0xFFF3EEE5);
  static const Color disabledText = textSecondary;
  static const Color disabledBorder = line;
  static const Color destructive = Color(0xFF7A2E2E);
  static const Color onDestructive = smWhite;
  static const Color destructiveSurface = Color(0xFFF2DFDD);

  // Disponibilidad y estados (TASK-195: Old Money, misma función). Cada par
  // texto/fondo supera 4.5:1 y la insignia conserva icono y texto, no solo color.
  static const Color available = Color(0xFFE6E8D5); // oliva suave
  static const Color onAvailable = Color(0xFF3D4A2E);
  static const Color laundry = Color(0xFFE2E7E9); // pizarra suave
  static const Color onLaundry = Color(0xFF2F4149);
  static const Color borrowed = Color(0xFFECE1DC); // arcilla
  static const Color onBorrowed = Color(0xFF5C3B33);
  static const Color seasonal = Color(0xFFF4EAD3); // dorado de otoño
  static const Color onSeasonal = Color(0xFF5C451F);
  static const Color archived = surfaceSubtle; // neutro
  static const Color onArchived = textSecondary;
  static const Color success = Color(0xFFE6E8D5);
  static const Color onSuccess = Color(0xFF3D4A2E);
  static const Color warning = Color(0xFFF5E6C8); // ámbar
  static const Color onWarning = Color(0xFF5C4300);
  static const Color error = destructiveSurface;
  static const Color onError = destructive;
  static const Color info = Color(0xFFE2E7E9);
  static const Color onInfo = Color(0xFF2F4149);

  // TASK-176: paleta Old Money de «Mi armario». Son tokens nuevos: no se
  // redefinen los anteriores porque otras pantallas todavía los consumen.
  static const Color oldMoneyBackground = Color(0xFFF9F6F0);
  static const Color oldMoneyGold = Color(0xFFC8A97E);
  static const Color oldMoneyText = Color(0xFF2C2C2C);
  static const Color oldMoneyCream = Color(0xFFFDFBF7);
  static const Color oldMoneyGoldSoft = Color(0xFFEFE4D3);
  static const Color oldMoneyMuted = Color(0xFF6B6459);
  static const Color oldMoneyLine = Color(0xFFE4D9C6);
  static const Color oldMoneyPhotoBackground = Color(0xFFF3EEE5);
}
