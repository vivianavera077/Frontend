import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_screen.dart';
import 'package:stylemate/features/profile/views/profile_settings_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

class _FakeSessionRepository implements SessionRepository {
  _FakeSessionRepository({this.currentProfile});

  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile;

  final StreamController<SessionStatus> _controller =
      StreamController<SessionStatus>.broadcast(sync: true);

  @override
  Stream<SessionStatus> get statusChanges => _controller.stream;

  @override
  Future<void> signOut() async =>
      _controller.add(SessionStatus.unauthenticated);

  void close() => _controller.close();
}

class _FakeProfileService implements ProfileService {
  _FakeProfileService(this.profile);

  final ProfileData? profile;

  @override
  Future<ProfileRow> fetchOwn(String userId) async => ProfileRow(
    nombre: profile?.nombre,
    estilos: profile?.estilos ?? const <String>[],
    colores: profile?.colores ?? const <String>[],
    tono: profile?.tono,
  );

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

class _CallCounter {
  int signOutCalls = 0;
  int verGuardadosCalls = 0;
}

/// Servicio de outfits guardados mínimo: solo se usa su listado real.
class _FakeSavedOutfits implements SavedOutfitService {
  _FakeSavedOutfits(this.outfits);

  final List<SavedOutfit> outfits;

  @override
  Future<void> save(
    String uid, {
    required String? fechaCivil,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
    required List<ItemGuardado> items,
  }) async {}

  @override
  Future<List<SavedOutfit>> listMine(String uid) async => outfits;

  @override
  Future<void> remove(String id, String uid) async {}
}

SavedOutfit _outfit(
  String id, {
  List<ItemGuardado> items = const <ItemGuardado>[],
  Map<String, Object?> criterios = const <String, Object?>{},
}) => SavedOutfit(
  id: id,
  fechaSeleccionada: null,
  criterios: criterios,
  sugerencias: const <String, Object?>{},
  createdAt: DateTime(2026, 12, 10),
  items: items,
);

/// Servicio de armario que no se consulta: solo satisface el constructor.
class _SinUsoGarmentService implements GarmentService {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('El armario no consulta en esta prueba');
}

/// Armario con prendas fijas, sin red ni carga.
class _ArmarioFijo extends WardrobeViewModel {
  _ArmarioFijo(this._prendas)
    : super(garmentService: _SinUsoGarmentService(), uid: 'user-1');

  final List<Garment> _prendas;

  @override
  List<Garment> get garments => List<Garment>.unmodifiable(_prendas);
}

Garment _prenda(String id, {String? color, String? colorDominante}) => Garment(
  id: id,
  photoPath: 'prendas/$id.jpg',
  categoria: 'camisas',
  color: color,
  colorDominante: colorDominante,
  createdAt: DateTime(2026, 12, 1),
);

ProfileData _perfilConPreferencias() => const ProfileData(
  userId: 'user-1',
  email: 'ana@ejemplo.com',
  nombre: 'Ana',
  colores: <String>['negro', 'dorado'],
  tono: 'medio',
);

/// Servicio que nunca responde: verifica que la pantalla no gire para siempre.
class _ServicioColgado implements ProfileService {
  @override
  Future<ProfileRow> fetchOwn(String userId) => Completer<ProfileRow>().future;

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;

  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async => 7;

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

Future<_CallCounter> _pumpProfile(
  WidgetTester tester, {
  required ProfileData? profile,
  VoidCallback? onVerGuardados,
  SavedOutfitService? savedOutfits,
  WardrobeViewModel? wardrobe,
}) async {
  final repo = _FakeSessionRepository(currentProfile: profile);
  final viewModel = ProfileViewModel(
    sessionRepository: repo,
    profileService: _FakeProfileService(profile),
  );
  final counter = _CallCounter();

  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    repo.close();
    viewModel.dispose();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: ProfileScreen(
        viewModel: viewModel,
        savedOutfitService: savedOutfits,
        wardrobe: wardrobe,
        onSignOutRequested: () async {
          counter.signOutCalls++;
        },
        onVerGuardados: onVerGuardados ?? () => counter.verGuardadosCalls++,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return counter;
}

void main() {
  group('P04 — perfil propio (RF-106)', () {
    testWidgets('muestra nombre, correo y preferencias vacías honestas', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      expect(find.byType(StyleMateLogo), findsOneWidget);
      expect(find.text('Mi perfil'), findsOneWidget);
      // TASK-200: el logo oficial de 84 domina sobre el título de 26.
      final logo = tester.widget<StyleMateLogo>(find.byType(StyleMateLogo));
      final titulo = tester.widget<Text>(find.text('Mi perfil'));
      expect(logo.width, 84);
      expect(titulo.style?.fontSize, 26);
      expect(logo.width, greaterThan(titulo.style!.fontSize!));
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('ana@ejemplo.com'), findsOneWidget);
      // Las preferencias viven en su pestaña; el acceso a editar es el lápiz.
      expect(find.text(ProfileData.emptyPreferencesMessage), findsNothing);
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      expect(find.text(ProfileData.emptyPreferencesMessage), findsOneWidget);
      expect(
        find.byKey(const ValueKey('perfil-ajustes-icono')),
        findsOneWidget,
      );
    });

    testWidgets('metadata vacía muestra «Sin nombre» sin inventar datos', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-2',
          metadata: <String, dynamic>{'nombre': '   '},
        ),
      );

      expect(find.text(ProfileData.fallbackName), findsOneWidget);
      expect(find.text('Sin correo'), findsOneWidget);
    });

    testWidgets('el engranaje abre Ajustes con Editar perfil', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();

      expect(find.text('Ajustes'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ajustes-editar-perfil')),
        findsOneWidget,
      );
      expect(find.text('Editar perfil'), findsOneWidget);
    });

    testWidgets('sin sesión muestra error con reintento', (tester) async {
      await _pumpProfile(tester, profile: null);

      expect(
        find.textContaining('No pudimos cargar tu perfil'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Reintentar'),
        findsOneWidget,
      );
    });
  });

  group('Perfil con pestañas Outfits y Preferencias', () {
    testWidgets('las dos pestañas alternan su contenido', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      expect(find.byKey(const ValueKey('perfil-segmento-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('perfil-segmento-1')), findsOneWidget);
      // Por defecto se abre Outfits; sin servicio lo informa con honestidad.
      expect(
        find.text('Los outfits guardados no están disponibles en esta sesión.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      expect(find.text('Aviso de repetición'), findsOneWidget);
    });

    testWidgets('la pestaña Outfits vuelve al pulsar de nuevo', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        onVerGuardados: () {},
      );

      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-0')));
      await tester.pumpAndSettle();
      expect(
        find.text('Los outfits guardados no están disponibles en esta sesión.'),
        findsOneWidget,
      );
    });

    testWidgets('el encabezado no se desplaza al cambiar a Preferencias', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      final double encabezadoEnOutfits = tester
          .getTopLeft(find.text('Mi perfil'))
          .dy;
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      final double encabezadoEnPreferencias = tester
          .getTopLeft(find.text('Mi perfil'))
          .dy;

      // TASK-139: mismo padding superior en ambos segmentos; el contenido no
      // se recentra según la altura de la pestaña.
      expect(encabezadoEnPreferencias, encabezadoEnOutfits);
    });

    testWidgets('un ViewModel nuevo se vuelve a cargar, no queda en loading', (
      tester,
    ) async {
      // main.dart crea el ProfileViewModel dentro del constructor de ruta: al
      // reconstruirse la página llega una instancia nueva sin `load()`.
      final repo = _FakeSessionRepository(
        currentProfile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );
      final primero = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      final segundo = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        repo.close();
        primero.dispose();
        segundo.dispose();
      });

      Widget pantalla(ProfileViewModel vm) => MaterialApp(
        theme: StyleMateTheme.light(),
        home: ProfileScreen(
          viewModel: vm,
          onSignOutRequested: () async {},
          onVerGuardados: () {},
        ),
      );

      await tester.pumpWidget(pantalla(primero));
      await tester.pumpAndSettle();
      expect(primero.status, ProfileLoadStatus.ready);

      await tester.pumpWidget(pantalla(segundo));
      await tester.pumpAndSettle();

      expect(segundo.status, ProfileLoadStatus.ready);
      expect(find.text('Ana'), findsOneWidget);
    });
  });

  testWidgets(
    'una consulta que nunca responde termina en error, no en círculo',
    (tester) async {
      final repo = _FakeSessionRepository(
        currentProfile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );
      final vm = ProfileViewModel(
        sessionRepository: repo,
        profileService: _ServicioColgado(),
      );
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        repo.close();
        vm.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: ProfileScreen(
            viewModel: vm,
            onSignOutRequested: () async {},
            onVerGuardados: () {},
          ),
        ),
      );
      // Primera pintura: se ve tu identidad aunque el servidor no responda.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Ana'), findsOneWidget);

      // Dos intentos de 8 s + espera: al final hay error con reintento.
      await tester.pump(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('No pudimos actualizar tu perfil.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    },
  );

  group('RF-105 — cierre de sesión confirmado', () {
    testWidgets('confirmar llama a signOut una sola vez', (tester) async {
      final counter = await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      // Cerrar sesión vive ahora en Ajustes (engranaje).
      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ajustes-cerrar-sesion')));
      await tester.pumpAndSettle();

      expect(find.text('¿Cerrar sesión?'), findsOneWidget);
      expect(find.text('Sí, cerrar sesión'), findsOneWidget);
      expect(counter.signOutCalls, 0);

      await tester.tap(find.text('Sí, cerrar sesión'));
      // El gate retira la ruta de inmediato; aquí no hay gate, así que el
      // indicador de carga sigue animando: se bombea un frame, no se espera
      // a que la animación termine.
      await tester.pump();
      await tester.pump();

      expect(counter.signOutCalls, 1);
    });

    testWidgets('cancelar no cierra la sesión', (tester) async {
      final counter = await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      // Cerrar sesión vive ahora en Ajustes (engranaje).
      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ajustes-cerrar-sesion')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(counter.signOutCalls, 0);
    });
  });

  group('TASK-189 — Perfil Old Money', () {
    testWidgets('identidad: iniciales, «+» de foto, conteos y engranaje', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana María'},
        ),
      );

      final Text iniciales = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-avatar-iniciales')),
      );
      expect(iniciales.data, 'AM');
      expect(find.byKey(const ValueKey('perfil-foto-boton')), findsOneWidget);
      expect(find.text('0 prendas · 0 outfits'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('perfil-ajustes-icono')),
        findsOneWidget,
      );
    });

    testWidgets('sin foto de perfil se muestra una sola inicial', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      final Text iniciales = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-avatar-iniciales')),
      );
      expect(iniciales.data, 'A');
    });

    testWidgets('preferencias: colores con nombre, tono y aviso', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: const ProfileData(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          nombre: 'Ana',
          colores: <String>['negro', 'dorado'],
          tono: 'medio',
        ),
      );
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('perfil-pref-color-negro')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('perfil-pref-color-dorado')),
        findsOneWidget,
      );
      expect(find.text('Negro'), findsOneWidget);
      expect(find.text('Dorado'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('perfil-pref-tono-medio')),
        findsOneWidget,
      );
      expect(find.text('Medio'), findsOneWidget);
      expect(find.text('Aviso de repetición'), findsOneWidget);
    });

    testWidgets('los conteos salen de la lista real de outfits', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit('o1'),
          _outfit('o2'),
        ]),
      );

      expect(find.text('0 prendas · 2 outfits'), findsOneWidget);
      expect(find.byKey(const ValueKey('perfil-outfit-o1')), findsOneWidget);
      expect(find.byKey(const ValueKey('perfil-outfit-o2')), findsOneWidget);
    });

    testWidgets('la pestaña activa lleva subrayado dorado', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      Color? subrayado(int indice) {
        final AnimatedContainer contenedor = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(ValueKey('perfil-segmento-$indice')),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final Decoration? decoracion = contenedor.decoration;
        return decoracion is BoxDecoration ? decoracion.color : null;
      }

      expect(subrayado(0), StyleMateColors.oldMoneyGold);
      expect(subrayado(1), Colors.transparent);

      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();

      expect(subrayado(0), Colors.transparent);
      expect(subrayado(1), StyleMateColors.oldMoneyGold);
    });

    testWidgets('Ajustes a 320 dp con fuente ampliada no desborda', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeSessionRepository(
        currentProfile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );
      final vm = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      addTearDown(() {
        repo.close();
        vm.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: ProfileSettingsScreen(
            viewModel: vm,
            onSignOutRequested: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('ajustes-editar-perfil')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('ajustes-cerrar-sesion')),
        findsOneWidget,
      );
    });
  });

  group('TASK-191 — Outfits del perfil Old Money', () {
    testWidgets('nombre derivado de los colores reales de las prendas', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1', color: 'negro'),
          _prenda('g2', colorDominante: 'dorado'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'camisa'),
              ItemGuardado(garmentId: 'g2', rol: 'pantalon'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(
        nombre.data,
        matches(RegExp(r'^Look (Negro & Dorado|Dorado & Negro)$')),
      );
    });

    testWidgets('sin colores usa la ocasión; sin datos, marcador honesto', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'con-ocasion',
            criterios: const <String, Object?>{'ocasion': 'fiesta'},
          ),
          _outfit('sin-datos'),
        ]),
      );

      expect(find.text('Look Fiesta'), findsOneWidget);
      expect(find.text('Outfit guardado'), findsOneWidget);
    });

    testWidgets('cuadrícula de 2 columnas con foto cuadrada', (tester) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit('o1'),
          _outfit('o2'),
        ]),
      );

      final Rect a = tester.getRect(
        find.byKey(const ValueKey('perfil-outfit-o1')),
      );
      final Rect b = tester.getRect(
        find.byKey(const ValueKey('perfil-outfit-o2')),
      );
      expect(a.top, b.top);
      expect(a.left, isNot(b.left));
      expect(a.width, b.width);
      final AspectRatio foto = tester.widget<AspectRatio>(
        find.descendant(
          of: find.byKey(const ValueKey('perfil-outfit-o1')),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(foto.aspectRatio, 1);
    });

    testWidgets('el menú conserva sus acciones con tipografía Old Money', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[_outfit('o1')]),
      );

      await tester.tap(find.byKey(const ValueKey('perfil-outfit-menu-o1')));
      await tester.pumpAndSettle();

      expect(find.text('Marcar como usado'), findsOneWidget);
      expect(find.text('Eliminar outfit'), findsOneWidget);
      for (final texto in <String>['Marcar como usado', 'Eliminar outfit']) {
        final Text titulo = tester.widget<Text>(find.text(texto));
        expect(titulo.style?.fontFamily, StyleMateTypography.fontDisplay);
      }

      // La acción real de eliminar sigue conectada a su confirmación.
      await tester.tap(find.text('Eliminar outfit'));
      await tester.pumpAndSettle();
      expect(find.text('¿Eliminar outfit?'), findsOneWidget);
    });

    testWidgets('línea resumen con las preferencias reales', (tester) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[]),
      );

      expect(
        find.text(
          'Colores favoritos: Negro, Dorado | Tono: Medio | Aviso: 7 días',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sin preferencias no se inventa la línea resumen', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[]),
      );

      expect(
        find.byKey(const ValueKey('perfil-outfits-resumen')),
        findsNothing,
      );
    });

    testWidgets('sin FAB de alta: el Perfil no crea outfits', (tester) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[_outfit('o1')]),
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('tocar la tarjeta conserva el detalle', (tester) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[_outfit('o1')]),
      );

      await tester.tap(find.byKey(const ValueKey('perfil-outfit-o1')));
      await tester.pumpAndSettle();
      expect(find.text('Tu outfit'), findsOneWidget);
    });

    testWidgets('320 dp con fuente ampliada no desborda', (tester) async {
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _FakeSessionRepository(
        currentProfile: _perfilConPreferencias(),
      );
      final vm = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      addTearDown(() {
        repo.close();
        vm.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: ProfileScreen(
            viewModel: vm,
            wardrobe: _ArmarioFijo(<Garment>[
              _prenda('g1', color: 'negro'),
              _prenda('g2', color: 'dorado'),
              _prenda('g3', color: 'blanco'),
              _prenda('g4', color: 'azul'),
              _prenda('g5', color: 'verde'),
            ]),
            savedOutfitService: _FakeSavedOutfits(<SavedOutfit>[
              _outfit(
                'o1',
                items: const <ItemGuardado>[
                  ItemGuardado(garmentId: 'g1', rol: 'camisa'),
                  ItemGuardado(garmentId: 'g2', rol: 'pantalon'),
                  ItemGuardado(garmentId: 'g3', rol: 'calzado'),
                  ItemGuardado(garmentId: 'g4', rol: 'accesorios'),
                  ItemGuardado(garmentId: 'g5', rol: 'accesorios', posicion: 1),
                ],
              ),
              _outfit('o2'),
            ]),
            onSignOutRequested: () async {},
            onVerGuardados: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('perfil-outfit-o1')), findsOneWidget);
    });
  });

  group('TASK-208 — nombre dinámico del outfit y subtítulo', () {
    testWidgets('tres prendas del mismo color se cuentan: «Look Negro»', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1', color: 'negro'),
          _prenda('g2', color: 'negro'),
          _prenda('g3', colorDominante: 'negro'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'superior'),
              ItemGuardado(garmentId: 'g2', rol: 'inferior'),
              ItemGuardado(garmentId: 'g3', rol: 'calzado'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(nombre.data, 'Look Negro');
    });

    testWidgets('el color más repetido gana al resto', (tester) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1', color: 'negro'),
          _prenda('g2', color: 'negro'),
          _prenda('g3', color: 'dorado'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'superior'),
              ItemGuardado(garmentId: 'g2', rol: 'inferior'),
              ItemGuardado(garmentId: 'g3', rol: 'calzado'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(nombre.data, 'Look Negro');
    });

    testWidgets('empate en el máximo une los colores con « & »', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1', color: 'negro'),
          _prenda('g2', color: 'dorado'),
          _prenda('g3', color: 'negro'),
          _prenda('g4', color: 'dorado'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'superior'),
              ItemGuardado(garmentId: 'g2', rol: 'inferior'),
              ItemGuardado(garmentId: 'g3', rol: 'calzado'),
              ItemGuardado(garmentId: 'g4', rol: 'accesorio'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(nombre.data, 'Look Negro & Dorado');
    });

    testWidgets('variantes del mismo color real cuentan juntas', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1', color: 'negro'),
          _prenda('g2', color: 'Negro carbón'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'superior'),
              ItemGuardado(garmentId: 'g2', rol: 'inferior'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(nombre.data, 'Look Negro');
    });

    testWidgets('sin color usa el rol dominante: «Conjunto Chaqueta»', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: _perfilConPreferencias(),
        wardrobe: _ArmarioFijo(<Garment>[
          _prenda('g1'),
          _prenda('g2'),
          _prenda('g3'),
        ]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[
          _outfit(
            'o1',
            items: const <ItemGuardado>[
              ItemGuardado(garmentId: 'g1', rol: 'chaqueta'),
              ItemGuardado(garmentId: 'g2', rol: 'superior'),
              ItemGuardado(garmentId: 'g3', rol: 'chaqueta'),
            ],
          ),
        ]),
      );

      final Text nombre = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-outfit-nombre-o1')),
      );
      expect(nombre.data, 'Conjunto Chaqueta');
    });

    testWidgets('subtítulo singular sin «Colección personal» y con aire', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        wardrobe: _ArmarioFijo(<Garment>[_prenda('g1', color: 'negro')]),
        savedOutfits: _FakeSavedOutfits(<SavedOutfit>[_outfit('o1')]),
      );

      final Text subtitulo = tester.widget<Text>(
        find.byKey(const ValueKey('perfil-subtitulo-coleccion')),
      );
      expect(subtitulo.data, '1 prenda · 1 outfit');
      expect(subtitulo.data, isNot(contains('Colección personal')));
      expect(subtitulo.style?.letterSpacing, greaterThan(0.2));
    });
  });
}
