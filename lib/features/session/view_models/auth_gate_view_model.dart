import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

/// Estado y decisiones de la navegación protegida (RF-104/RF-105).
///
/// La vista solo observa [status] y delega el cierre a [signOut]; no existen
/// sesiones simuladas ni renovación manual de tokens.
class AuthGateViewModel extends ChangeNotifier {
  AuthGateViewModel({required SessionRepository repository})
    : _repository = repository; // ignore: prefer_initializing_formals

  final SessionRepository _repository;
  StreamSubscription<SessionStatus>? _subscription;

  SessionStatus _status = SessionStatus.unknown;
  SessionStatus get status => _status;

  bool _started = false;

  /// Lee la sesión persistida y comienza a escuchar los cambios del SDK.
  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _setStatus(_repository.initialStatus);
    _subscription = _repository.statusChanges.listen(_setStatus);
  }

  /// Confirmación explícita tras un inicio de sesión correcto (RF-103 → P05).
  void notifyAuthenticated() => _setStatus(SessionStatus.authenticated);

  /// Cierre del flujo de recuperación (RF-112): la sesión temporal ya se cerró
  /// en el gateway, así que solo se cambia el destino del gate a login.
  void notifyRecoveryCompleted() => _setStatus(SessionStatus.unauthenticated);

  /// Cierra la sesión y fuerza el destino de login aunque el stream tardase.
  Future<void> signOut() async {
    await _repository.signOut();
    _setStatus(SessionStatus.unauthenticated);
  }

  void _setStatus(SessionStatus next) {
    if (_status == next) {
      return;
    }
    _status = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
