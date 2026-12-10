import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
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
    // El aviso vive en la pestaña Preferencias.
    await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
    await tester.pumpAndSettle();

    expect(
      find.text('Aviso de repetición', skipOffstage: false),
      findsOneWidget,
    );
    for (final dias in <int>[3, 7, 14, 30]) {
      expect(
        find.byKey(ValueKey('chip-$dias'), skipOffstage: false),
        findsOneWidget,
      );
    }
    ChoiceChip chipDe(int dias) => tester.widget<ChoiceChip>(
      find.byKey(ValueKey('chip-$dias'), skipOffstage: false),
    );
    expect(chipDe(7).selected, isTrue);
    expect(chipDe(14).selected, isFalse);
    expect(chipDe(3).selected, isFalse);
    expect(chipDe(30).selected, isFalse);
    // TASK-139: sin visto y con el número completo garantizado (una línea,
    // sin punto suspensivo) en las cuatro opciones.
    for (final dias in <int>[3, 7, 14, 30]) {
      expect(chipDe(dias).showCheckmark, isFalse);
      final Text numero = tester.widget<Text>(
        find.descendant(
          of: find.byKey(ValueKey('chip-$dias'), skipOffstage: false),
          matching: find.text('$dias', skipOffstage: false),
        ),
      );
      expect(numero.maxLines, 1);
      expect(numero.softWrap, isFalse);
      expect(numero.overflow, isNot(TextOverflow.ellipsis));
    }
    final double anchoAntes14 = tester
        .getSize(find.byKey(const ValueKey('chip-14')))
        .width;
    expect(
      find.text(
        'Te avisaremos si vuelves a usar una combinación dentro de este '
        'periodo. No bloquea ni cuenta guardados sin uso.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('chip-14'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('chip-14'), skipOffstage: false),
    );
    await tester.pumpAndSettle();
    expect(servicio.escritos, <int>[14]);
    expect(chipDe(14).selected, isTrue);
    // El ancho no cambia al seleccionar: el número completo sigue visible.
    expect(
      tester.getSize(find.byKey(const ValueKey('chip-14'))).width,
      anchoAntes14,
    );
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
    await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 dp con fuente ampliada no desborda', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = ProfileViewModel(
      sessionRepository: _Sesion(),
      profileService: _Servicio(),
    );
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
          onSignOutRequested: () async {},
          onVerGuardados: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'identidad y outfits');
    await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'preferencias');
  });
}
