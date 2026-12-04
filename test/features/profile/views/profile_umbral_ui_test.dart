import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _Sesion implements SessionRepository {
  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile = const ProfileData(
    userId: 'u-1',
    email: 'a@b.c',
  );

  @override
  Stream<SessionStatus> get statusChanges =>
      const Stream<SessionStatus>.empty();

  @override
  Future<void> signOut() async {}
}

class _Servicio implements ProfileService {
  final List<int> escritos = <int>[];
  int umbral = 7;

  @override
  Future<ProfileRow> fetchOwn(String userId) async => const ProfileRow();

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
  Future<int> fetchRepeticionUmbral(String userId) async => umbral;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async {
    escritos.add(dias);
    umbral = dias;
    return true;
  }
}

void main() {
  testWidgets('Perfil muestra cuatro chips y conserva el patrón TASK-044', (
    tester,
  ) async {
    final servicio = _Servicio();
    final vm = ProfileViewModel(
      sessionRepository: _Sesion(),
      profileService: servicio,
    );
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
    await tester.pumpAndSettle();

    expect(find.text('Aviso de repetición'), findsOneWidget);
    for (final dias in <int>[3, 7, 14, 30]) {
      expect(find.byKey(ValueKey('umbral-$dias')), findsOneWidget);
    }
    StyleMateCatalogChip chipDe(int dias) =>
        tester.widget<StyleMateCatalogChip>(
          find.ancestor(
            of: find.byKey(ValueKey('umbral-$dias')),
            matching: find.byType(StyleMateCatalogChip),
          ),
        );
    expect(chipDe(7).selected, isTrue);
    expect(chipDe(14).selected, isFalse);
    expect(
      find.text(
        'Te avisaremos si vuelves a usar una combinación dentro de este '
        'periodo. No bloquea ni cuenta guardados sin uso.',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('umbral-14')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('umbral-14')));
    await tester.pumpAndSettle();
    expect(servicio.escritos, <int>[14]);
    expect(chipDe(14).selected, isTrue);
  });

  testWidgets('a 320 dp los chips envuelven sin desbord', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = ProfileViewModel(
      sessionRepository: _Sesion(),
      profileService: _Servicio(),
    );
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
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
