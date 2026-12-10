import 'package:flutter/foundation.dart';

/// Configuración del cliente StyleMate (RF-101/103, TASK-003 Fase 5).
///
/// Los valores pueden sobrescribirse con `--dart-define`, nunca se leen desde
/// archivos `.env` incluidos en el repositorio. Desde TASK-031, `SUPABASE_URL` y
/// `SUPABASE_ANON_KEY` tienen como valor por defecto la configuración pública
/// del proyecto existente, de modo que el APK de producción funciona sin que
/// la usuaria configure nada; un define explícito (por ejemplo, una cadena
/// vacía) sigue pudiendo desactivarlos. Si faltan, la aplicación abre en modo
/// visualización y muestra un aviso; no simula una sesión ni inventa datos.
///
/// TASK-076/080: la URL de la API tiene una sola fuente, `AppConfig`. El valor
/// por defecto de producción es la URL HTTPS pública de Railway; `API_BASE_URL`
/// por `--dart-define` solo la sobrescribe en pruebas locales. Es el HOST sin
/// `/api/v1` y sin barra final; cada servicio concatena sus propias rutas
/// (`/api/v1/health`, `/api/v1/agent/recommend`, ...). La usuaria nunca escribe
/// una IP, un servidor ni una clave en la aplicación.
class AppConfig {
  AppConfig._();

  static const String supabaseUrlEnvVar = 'SUPABASE_URL';
  static const String supabaseAnonKeyEnvVar = 'SUPABASE_ANON_KEY';
  static const String apiBaseUrlEnvVar = 'API_BASE_URL';
  static const String authRedirectUrlEnvVar = 'AUTH_REDIRECT_URL';

  /// TASK-020: indicador temporal de QA del origen de las sugerencias.
  /// `false` por defecto: la interfaz de producción no muestra este dato
  /// técnico. Solo se activa con `--dart-define=SM_SHOW_SOURCE=true`.
  static const String showSourceEnvVar = 'SM_SHOW_SOURCE';
  static const bool showSource = bool.fromEnvironment(
    showSourceEnvVar,
    defaultValue: false,
  );

  static const String supabaseUrl = String.fromEnvironment(
    supabaseUrlEnvVar,
    defaultValue: 'https://qvauynfoygjxsxtblatl.supabase.co',
  );

  /// Clave publicable del proyecto (no `service_role`). Nunca va en mensajes
  /// de interfaz ni en registros; aquí solo se usa para iniciar el SDK.
  static const String supabaseAnonKey = String.fromEnvironment(
    supabaseAnonKeyEnvVar,
    defaultValue: 'sb_publishable_XVjxNPtyY8nUlJaewWB3EA_eowJ8t6a',
  );

  /// Única fuente de la URL base de la API (TASK-076). Solo el HOST HTTPS:
  /// sin `/api/v1` y sin barra final; los servicios concatenan sus rutas.
  /// Vacío significa «sin base propia»: se usa [produccionApiBaseUrl] en
  /// todos los modos, incluida la depuración. Un define explícito sigue
  /// sobrescribiéndola para desarrollo local (ver [resolvedApiBaseUrl]).
  /// Nunca se configura desde la interfaz ni desde un `.env`; no contiene
  /// claves ni tokens.
  static const String apiBaseUrl = String.fromEnvironment(
    apiBaseUrlEnvVar,
    defaultValue: '',
  );

  /// URL pública HTTPS del backend desplegado en Railway (TASK-078/080).
  /// Solo el HOST: sin `/api/v1` y sin barra final; los servicios concatenan
  /// sus rutas. No es un secreto: nunca contiene token, clave ni dato de
  /// cuenta. Es la base por defecto de todos los modos; `API_BASE_URL` por
  /// `--dart-define` la sobrescribe para desarrollo local.
  static const String produccionApiBaseUrl =
      'https://perfect-charisma-production.up.railway.app';

  /// Las direcciones de desarrollo (`10.0.2.2`/`localhost`) solo se usan si
  /// se pasa `--dart-define=API_BASE_URL=...` en una compilación de depuración.
  /// La bandera de QA [showSource] no habilita servidores ni configuración
  /// desde la interfaz. Nunca se muestran en pantallas, avisos ni registros.
  static bool get desarrolloHabilitado => kDebugMode;

  /// Retorno del correo de confirmación de Supabase Auth (RF-101/103).
  /// Debe coincidir con el redirect registrado en Supabase Dashboard.
  static const String authRedirectUrl = String.fromEnvironment(
    authRedirectUrlEnvVar,
    defaultValue: 'com.stylemate.stylemate://login-callback',
  );

  /// Emulador Android: `10.0.2.2` es el host de la máquina anfitriona.
  /// Referencia para desarrollo local con
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:3000`; ya no es la base por
  /// defecto de la depuración (ver [resolvedApiBaseUrl]).
  static const String defaultApiBaseUrlAndroidEmulator = 'http://10.0.2.2:3000';

  /// Web de previsualización y escritorio local. Igualmente solo como
  /// referencia para `--dart-define`; no es la base por defecto.
  static const String defaultApiBaseUrlLocal = 'http://localhost:3000';

  /// Comprobación pura y reutilizable de la configuración. Permite cubrir la
  /// degradación con cadenas vacías sin depender de los valores compilados.
  static bool isConfigured(String url, String key) =>
      url.trim().isNotEmpty && key.trim().isNotEmpty;

  /// `true` solo si ambas variables de Supabase están definidas y no vacías.
  static bool get isSupabaseConfigured =>
      isConfigured(supabaseUrl, supabaseAnonKey);

  static bool get isSupabaseMissing => !isSupabaseConfigured;

  /// URL efectiva de la API, sin barra final:
  ///  - `API_BASE_URL` por `--dart-define` (override de desarrollo local o
  ///    pruebas; sin `/api/v1` ni barra final), o
  ///  - [produccionApiBaseUrl], la URL HTTPS pública de Railway, por defecto
  ///    en TODOS los modos, incluida la depuración: un APK de depuración en un
  ///    teléfono físico también alcanza el backend real.
  /// Los servicios concatenan sus rutas a esta base; aquí no se añade prefijo.
  static String get resolvedApiBaseUrl {
    final override = apiBaseUrl.trim();
    if (override.isNotEmpty) {
      return normalizeBaseUrl(override);
    }
    return produccionApiBaseUrl;
  }

  /// Valor de referencia documentado para cada destino de desarrollo local.
  /// Solo se usa si se pasa explícitamente por `--dart-define`; no es un
  /// valor por defecto de [resolvedApiBaseUrl].
  static String defaultApiBaseUrlFor({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isWeb) {
      return defaultApiBaseUrlLocal;
    }
    if (platform == TargetPlatform.android) {
      return defaultApiBaseUrlAndroidEmulator;
    }
    return defaultApiBaseUrlLocal;
  }

  /// Quita espacios y la barra final para poder concatenar rutas absolutas.
  /// No añade ni quita `/api/v1`: cada servicio escribe su propia ruta.
  static String normalizeBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Aviso mostrado cuando falta configuración de Supabase.
  static const String missingConfigurationMessage =
      'Falta configurar la conexión con Supabase (SUPABASE_URL y '
      'SUPABASE_ANON_KEY). Las pantallas se muestran en modo visualización: '
      'todavía no se puede crear una cuenta ni iniciar sesión.';
}
