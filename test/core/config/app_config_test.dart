import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';

void main() {
  group('AppConfig — configuración por --dart-define', () {
    test('referencia de desarrollo local del emulador Android', () {
      expect(
        AppConfig.defaultApiBaseUrlFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        'http://10.0.2.2:3000',
      );
    });

    test('referencia de desarrollo local para web y escritorio', () {
      expect(
        AppConfig.defaultApiBaseUrlFor(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        'http://localhost:3000',
      );
      expect(
        AppConfig.defaultApiBaseUrlFor(
          isWeb: false,
          platform: TargetPlatform.windows,
        ),
        'http://localhost:3000',
      );
    });

    test('normaliza la URL base quitando la barra final', () {
      expect(
        AppConfig.normalizeBaseUrl(' http://localhost:3000/ '),
        'http://localhost:3000',
      );
      expect(
        AppConfig.normalizeBaseUrl('http://10.0.2.2:3000'),
        'http://10.0.2.2:3000',
      );
    });

    test(
      'sin --dart-define usa la URL de producción incluso en depuración',
      () {
        // flutter test se ejecuta en kDebugMode y como Android: el modo ya no
        // cambia la base; un APK de depuración en teléfono físico también debe
        // alcanzar el backend real.
        expect(AppConfig.resolvedApiBaseUrl, AppConfig.produccionApiBaseUrl);
        expect(AppConfig.resolvedApiBaseUrl, isNot('http://10.0.2.2:3000'));
        expect(AppConfig.resolvedApiBaseUrl, isNot('http://localhost:3000'));
      },
    );

    test('TASK-080: la base de producción es la URL pública de Railway', () {
      // URL real fijada en AppConfig (TASK-078/080): host HTTPS, sin /api/v1
      // ni barra final. No es un secreto: nunca incluye IP ni credenciales.
      expect(
        AppConfig.produccionApiBaseUrl,
        'https://perfect-charisma-production.up.railway.app',
      );
      expect(AppConfig.produccionApiBaseUrl, startsWith('https://'));
      expect(AppConfig.produccionApiBaseUrl, isNot(endsWith('/')));
      expect(AppConfig.produccionApiBaseUrl, isNot(contains('/api/v1')));
      expect(AppConfig.produccionApiBaseUrl, isNot(contains('supabase.co')));
      expect(AppConfig.produccionApiBaseUrl, isNot(contains('localhost')));
      expect(AppConfig.produccionApiBaseUrl, isNot(contains('10.0.2.2')));
    });

    test('API_BASE_URL por --dart-define sobrescribe la base por defecto', () {
      const definido = String.fromEnvironment('API_BASE_URL', defaultValue: '');
      expect(AppConfig.apiBaseUrl, definido);
      if (definido.isEmpty) {
        // Sin define se usa producción, también en depuración.
        expect(AppConfig.resolvedApiBaseUrl, AppConfig.produccionApiBaseUrl);
        return;
      }
      expect(
        AppConfig.resolvedApiBaseUrl,
        AppConfig.normalizeBaseUrl(definido),
      );
    });

    test('la configuración de desarrollo solo existe con bandera de build', () {
      // flutter test corre en kDebugMode, por lo que la bandera está activa;
      // el valor compilado nunca se muestra en la interfaz.
      expect(AppConfig.desarrolloHabilitado, isTrue);
    });

    test('showSource usa SM_SHOW_SOURCE y es false por defecto', () {
      expect(AppConfig.showSourceEnvVar, 'SM_SHOW_SOURCE');
      expect(
        AppConfig.showSource,
        const bool.fromEnvironment('SM_SHOW_SOURCE', defaultValue: false),
      );
    });

    test('showSource refleja el valor compilado (true con --dart-define)', () {
      const activado = bool.fromEnvironment(
        'SM_SHOW_SOURCE',
        defaultValue: false,
      );
      // Sin dart-define se comprueba el valor por defecto; con
      // --dart-define=SM_SHOW_SOURCE=true se comprueba la activación.
      expect(AppConfig.showSource, activado ? isTrue : isFalse);
    });

    test('la configuración pública por defecto está lista para producción', () {
      expect(AppConfig.supabaseUrl, 'https://qvauynfoygjxsxtblatl.supabase.co');
      // Solo se comprueba el prefijo: la clave completa no se imprime ni se
      // copia en mensajes de prueba (TASK-031).
      expect(AppConfig.supabaseAnonKey, startsWith('sb_publishable_'));
      expect(AppConfig.supabaseAnonKey, isNot(contains('service_role')));
      expect(AppConfig.isSupabaseConfigured, isTrue);
      expect(AppConfig.isSupabaseMissing, isFalse);
    });

    test('isConfigured degrada con valores vacíos o solo espacios', () {
      // Un --dart-define explícito con cadena vacía puede desactivar la
      // configuración; la lógica pura se comprueba sin credenciales reales.
      expect(AppConfig.isConfigured('', ''), isFalse);
      expect(AppConfig.isConfigured('   ', 'clave'), isFalse);
      expect(AppConfig.isConfigured('url', ''), isFalse);
      expect(AppConfig.isConfigured('url', 'clave'), isTrue);
    });

    test('SupabaseBootstrap avisa en vez de romper el arranque', () {
      SupabaseBootstrap.resetForTesting();

      expect(SupabaseBootstrap.isConfigured, isTrue);
      expect(SupabaseBootstrap.canUseAuth, isFalse);
      expect(SupabaseBootstrap.needsAttention, isTrue);
      expect(
        SupabaseBootstrap.issueMessage,
        contains('no se pudo inicializar'),
      );
    });

    test('initialize con la configuración pública no lanza', () async {
      // El SDK usa shared_preferences; en flutter test se simula ese canal
      // para comprobar el arranque sin depender de plugins del dispositivo.
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('plugins.flutter.io/shared_preferences');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            return call.method == 'getAll' ? <String, Object>{} : null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      SupabaseBootstrap.resetForTesting();

      await SupabaseBootstrap.initialize();

      // El SDK puede quedar listo o degradar; en ambos casos el aviso
      // refleja fielmente el estado, sin interrumpir el arranque.
      expect(
        SupabaseBootstrap.needsAttention,
        SupabaseBootstrap.canUseAuth ? isFalse : isTrue,
      );
    });
  });
}
