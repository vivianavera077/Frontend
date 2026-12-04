import 'package:flutter/foundation.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Arranque controlado del SDK de Supabase Auth.
///
/// La aplicación debe abrir aunque falte configuración o el SDK no pueda
/// inicializarse (previsualización web sin credenciales). En ese caso
/// [canUseAuth] es `false`, ningún flujo simula una sesión y la interfaz
/// muestra [issueMessage].
class SupabaseBootstrap {
  SupabaseBootstrap._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static bool get isConfigured => AppConfig.isSupabaseConfigured;

  /// Solo con configuración válida e inicialización real completada.
  static bool get canUseAuth => _initialized;

  static const String initializationFailureMessage =
      'La conexión con Supabase no se pudo inicializar con los valores '
      'recibidos. Las pantallas se muestran en modo visualización: todavía no '
      'se puede crear una cuenta ni iniciar sesión.';

  /// Aviso a mostrar en pantalla, o `null` si la autenticación está lista.
  static String? get issueMessage {
    if (!isConfigured) {
      return AppConfig.missingConfigurationMessage;
    }
    if (!_initialized) {
      return initializationFailureMessage;
    }
    return null;
  }

  static bool get needsAttention => issueMessage != null;

  /// Inicializa Supabase Auth únicamente cuando hay configuración.
  ///
  /// No propaga excepciones: un fallo de configuración degrada a modo
  /// visualización en lugar de impedir el arranque.
  static Future<void> initialize() async {
    if (!isConfigured || _initialized) {
      return;
    }
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl.trim(),
        publishableKey: AppConfig.supabaseAnonKey.trim(),
        // Declaración explícita: el SDK observa deep links y usa PKCE por
        // defecto, pero se fija aquí para auditar el retorno del correo.
        authOptions: const FlutterAuthClientOptions(
          detectSessionInUri: true,
          authFlowType: AuthFlowType.pkce,
        ),
      );
      _initialized = true;
    } catch (error) {
      _initialized = false;
      debugPrint('StyleMate: Supabase Auth no se pudo inicializar ($error).');
    }
  }

  /// Solo para pruebas: descarta el estado de inicialización local.
  @visibleForTesting
  static void resetForTesting() {
    _initialized = false;
  }
}
