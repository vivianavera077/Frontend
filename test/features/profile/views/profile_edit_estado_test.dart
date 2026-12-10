import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_edit_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _Sesion implements SessionRepository {
  _Sesion({this.currentProfile});

  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile;

  @override
  Stream<SessionStatus> get statusChanges =>
      const Stream<SessionStatus>.empty();

  @override
  Future<void> signOut() async {}
}

class _Servicio implements ProfileService {
  _Servicio({this.row = const ProfileRow(), this.fetchError, this.completer});

  final ProfileRow row;
  final Object? fetchError;

  /// Si se entrega, `fetchOwn` queda pendiente hasta completarlo.
  final Completer<ProfileRow>? completer;
  int fetchCalls = 0;

  @override
  Future<ProfileRow> fetchOwn(String userId) {
    fetchCalls++;
    final pendiente = completer;
    if (pendiente != null) {
      return pendiente.future;
    }
    final error = fetchError;
    if (error != null) {
      return Future<ProfileRow>.error(error);
    }
    return Future<ProfileRow>.value(row);
  }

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

const ProfileData _perfilSesion = ProfileData(
  userId: 'u-1',
  email: 'ana@ejemplo.com',
);

ProfileViewModel _vm(_Servicio servicio) => ProfileViewModel(
  sessionRepository: _Sesion(currentProfile: _perfilSesion),
  profileService: servicio,
);

Future<void> _pintarEdit(WidgetTester tester, ProfileViewModel vm) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    vm.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: ProfileEditScreen(viewModel: vm),
    ),
  );
}

void main() {
  group('TASK-148 — Editar perfil nunca se queda cargando', () {
    testWidgets('un ViewModel sin cargar se carga solo y muestra el form', (
      tester,
    ) async {
      final servicio = _Servicio(row: const ProfileRow(nombre: 'Ana'));
      final vm = _vm(servicio);

      await _pintarEdit(tester, vm);
      await tester.pumpAndSettle();

      expect(servicio.fetchCalls, 1);
      expect(vm.status, ProfileLoadStatus.ready);
      expect(find.text('Cargando tu perfil…'), findsNothing);
      final TextField nombre = tester.widget<TextField>(
        find.byType(TextField).first,
      );
      expect(nombre.controller!.text, 'Ana');
    });

    testWidgets('respuesta lenta: la carga se acota y se puede reintentar', (
      tester,
    ) async {
      final colgado = Completer<ProfileRow>();
      final servicio = _Servicio(completer: colgado);
      final vm = _vm(servicio);

      await _pintarEdit(tester, vm);
      // 8 s del primer intento + 1 s de espera + 8 s del segundo.
      await tester.pump(const Duration(seconds: 18));
      await tester.pump();

      expect(vm.status, ProfileLoadStatus.error);
      expect(find.text('Cargando tu perfil…'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      // El formulario sigue disponible y editable.
      await tester.enterText(find.byType(TextField).first, 'Luisa');
      expect(find.text('Luisa'), findsWidgets);
      colgado.complete(const ProfileRow());
    });

    testWidgets('error de red: mensaje comprensible y reintento', (
      tester,
    ) async {
      final servicio = _Servicio(
        fetchError: const ProfileServiceException('sin conexión'),
      );
      final vm = _vm(servicio);

      await _pintarEdit(tester, vm);
      await tester.pump(const Duration(seconds: 18));
      await tester.pump();

      expect(find.text('sin conexión'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Datos visibles'), findsOneWidget);
    });

    testWidgets('sin sesión: formulario vacío editable, no spinner eterno', (
      tester,
    ) async {
      final servicio = _Servicio(
        fetchError: const ProfileServiceException('sin conexión'),
      );
      final vm = ProfileViewModel(
        sessionRepository: _Sesion(),
        profileService: servicio,
      );

      await _pintarEdit(tester, vm);
      // 6 s esperando sesión y luego el error, sin consultar el servicio.
      await tester.pump(const Duration(seconds: 8));
      await tester.pump();

      expect(vm.status, ProfileLoadStatus.error);
      expect(vm.errorMessage, ProfileViewModel.noSessionMessage);
      expect(find.text('Cargando tu perfil…'), findsNothing);
      expect(find.text('Datos visibles'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Ana');
      final TextField nombre = tester.widget<TextField>(
        find.byType(TextField).first,
      );
      expect(nombre.controller!.text, 'Ana');
    });

    testWidgets('el contenido queda arriba con y sin datos', (tester) async {
      final vmConDatos = _vm(_Servicio(row: const ProfileRow(nombre: 'Ana')));
      await _pintarEdit(tester, vmConDatos);
      await tester.pumpAndSettle();
      final double conDatos = tester.getTopLeft(find.text('Editar perfil')).dy;
      expect(conDatos, lessThan(100));

      final vmSinDatos = _vm(
        _Servicio(fetchError: const ProfileServiceException('sin conexión')),
      );
      await _pintarEdit(tester, vmSinDatos);
      await tester.pump(const Duration(seconds: 18));
      await tester.pump();
      final double sinDatos = tester.getTopLeft(find.text('Editar perfil')).dy;

      expect(sinDatos, conDatos);
    });
  });

  group('TASK-148 — ProfileViewModel.load acotada', () {
    test('dos llamadas seguidas comparten una sola consulta', () async {
      final pendiente = Completer<ProfileRow>();
      final servicio = _Servicio(completer: pendiente);
      final vm = _vm(servicio);
      addTearDown(vm.dispose);

      final primera = vm.load();
      final segunda = vm.load();
      expect(servicio.fetchCalls, 1);

      pendiente.complete(const ProfileRow(nombre: 'Ana'));
      await primera;
      await segunda;
      expect(vm.status, ProfileLoadStatus.ready);
    });

    test('un error inesperado también sale de loading', () async {
      final servicio = _Servicio(fetchError: StateError('boom'));
      final vm = _vm(servicio);
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.status, ProfileLoadStatus.error);
      expect(vm.errorMessage, ProfileViewModel.unexpectedLoadMessage);
    });
  });

  group('TASK-189 — Editar perfil Old Money', () {
    testWidgets(
      'las 14 bolitas incluyen dorado y plateado y seleccionan varias',
      (tester) async {
        final vm = _vm(_Servicio(row: const ProfileRow(nombre: 'Ana')));
        await _pintarEdit(tester, vm);
        await tester.pumpAndSettle();

        expect(ProfilePreferenceCatalog.colorIds.length, 14);
        expect(
          ProfilePreferenceCatalog.colorIds,
          containsAll(<String>['dorado', 'plateado']),
        );
        for (final id in ProfilePreferenceCatalog.colorIds) {
          expect(
            find.byKey(
              ValueKey<String>('perfil-color-chip-$id'),
              skipOffstage: false,
            ),
            findsOneWidget,
          );
        }

        await tester.ensureVisible(
          find.byKey(const ValueKey('perfil-color-chip-negro')),
        );
        await tester.tap(find.byKey(const ValueKey('perfil-color-chip-negro')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey('perfil-color-chip-dorado')),
        );
        await tester.tap(
          find.byKey(const ValueKey('perfil-color-chip-dorado')),
        );
        await tester.pump();

        expect(vm.draftColores, containsAll(<String>['negro', 'dorado']));
        expect(find.textContaining('Seleccionados:'), findsOneWidget);
      },
    );

    testWidgets('los 6 tonos, el campo libre y el guardado siguen presentes', (
      tester,
    ) async {
      final vm = _vm(_Servicio(row: const ProfileRow(nombre: 'Ana')));
      await _pintarEdit(tester, vm);
      await tester.pumpAndSettle();

      for (final id in ProfilePreferenceCatalog.tonoIds) {
        expect(
          find.byKey(ValueKey<String>('perfil-tono-$id'), skipOffstage: false),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const ValueKey('perfil-color-escrito')),
        findsOneWidget,
      );
      expect(find.text('Guardar cambios'), findsOneWidget);
    });

    testWidgets('a 320 dp con fuente ampliada no desborda', (tester) async {
      final vm = _vm(_Servicio(row: const ProfileRow(nombre: 'Ana')));
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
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
          home: ProfileEditScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
