import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_edit_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _Sesion implements SessionRepository {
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

class _Servicio implements ProfileService {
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
  Future<int> fetchRepeticionUmbral(String userId) async => 7;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

void main() {
  testWidgets('TASK-032: Editar perfil sin texto «Volver» y flecha común', (
    tester,
  ) async {
    final sesion = _Sesion()
      ..currentProfile = const ProfileData(userId: 'u-1', email: 'u@test.dev');
    final vm = ProfileViewModel(
      sessionRepository: sesion,
      profileService: _Servicio(),
    );
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      sesion.close();
      vm.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: ProfileEditScreen(viewModel: vm),
      ),
    );
    await tester.pump();

    expect(find.text('Volver'), findsNothing);
    final flecha = find.byKey(const ValueKey('volver-perfil-editar'));
    expect(flecha, findsOneWidget);
    expect(tester.getTopLeft(flecha).dx, 8);
    expect(tester.getSize(flecha).width, 48);
    expect(tester.getSize(flecha).height, 48);
    expect(find.bySemanticsLabel('Volver al perfil'), findsOneWidget);
    expect(tester.widget<IconButton>(flecha).tooltip, 'Volver al perfil');
    expect(tester.widget<IconButton>(flecha).onPressed, isNotNull);
  });
}
