import 'package:material_ui/material_ui.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:stylemate/features/session/view_models/auth_gate_view_model.dart';

/// Nombres de ruta del área de sesión (RF-104/RF-105).
///
/// Rutas fijas: ninguna depende de parámetros externos ni de la identidad de la
/// usuaria, de modo que el destino tras el cierre siempre es el inicio de sesión.
abstract final class SessionRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String privateRoot = '/private';

  /// P09 — solicitud de enlace (RF-112). Se alcanza desde el flujo de
  /// recuperación; no es destino automático del gate.
  static const String recoveryRequest = '/recovery-request';

  /// P10 — nueva contraseña (RF-112). Ruta fija del gate para `recovery`:
  /// no depende de parámetros externos ni de la identidad de la usuaria.
  static const String recovery = '/recovery';
}

/// Decide el destino seguro según el estado de sesión (RF-104/RF-105, RF-112).
///
/// El estado `recovery` conduce solo a P10: la sesión temporal del enlace no
/// abre nunca `privateRoot`. No valida credenciales, guarda tokens ni renueva
/// la sesión: solo observa
/// [AuthGateViewModel] y reconstruye la pila con `pushNamedAndRemoveUntil`,
/// para que el botón Atrás nunca reabra pantallas privadas tras cerrar sesión.
/// Se coloca por encima de `MaterialApp` y comparte su `navigatorKey`, así que
/// permanece vivo aunque se retiren todas las rutas.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.viewModel,
    required this.navigatorKey,
    required this.child,
  });

  final AuthGateViewModel viewModel;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  SessionStatus? _lastNavigated;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onStatusChanged);
    widget.viewModel.start();
  }

  void _onStatusChanged() {
    // Solo durante el primer frame el navegador todavía no está montado; los
    // cambios posteriores (login, logout) navegan de forma inmediata.
    if (widget.navigatorKey.currentState == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _navigate());
      return;
    }
    _navigate();
  }

  void _navigate() {
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) {
      return;
    }
    final status = widget.viewModel.status;
    if (_lastNavigated == status) {
      return;
    }
    _lastNavigated = status;

    final routeName = switch (status) {
      SessionStatus.unknown => SessionRoutes.splash,
      SessionStatus.authenticated => SessionRoutes.privateRoot,
      SessionStatus.unauthenticated => SessionRoutes.login,
      SessionStatus.recovery => SessionRoutes.recovery,
    };
    navigator.pushNamedAndRemoveUntil(routeName, (_) => false);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onStatusChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
