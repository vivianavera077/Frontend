/// Constantes base del cliente Flutter de StyleMate.
///
/// Contienen los límites y valores fijos del DERCAS que aplican directamente a
/// los requisitos RF-101, RF-102 y RF-103 del lote TASK-003 (Fase 5).
/// La configuración que llega por `--dart-define` vive en `AppConfig`.
class StyleMateConstants {
  StyleMateConstants._();

  // Identidad visual oficial (Fase 2 — diseño aprobado por Viviana).
  static const String appName = 'StyleMate';
  static const String appTagline = 'Mesa de estilo viva';

  // Límites de validación y política de contraseña (DERCAS + decisiones TASK-003).
  static const int passwordMinLength = 8;
  static const int emailMaxLength = 254;

  // Dimensiones de la interfaz (proporción del prototipo P02/P03, app móvil).
  static const int appMaxWidth = 390;
  static const double controlHeight = 52;
  static const double buttonHeight = 52;

  // Relación de aspecto del logotipo oficial (assets/images/StyleMate.png).
  static const double logoAspectRatio = 1536 / 1024;
}
