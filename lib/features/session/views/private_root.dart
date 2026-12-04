import 'package:material_ui/material_ui.dart';

/// Raíz del área protegida: bloquea el botón Atrás del sistema solo aquí.
///
/// La pantalla de inicio de sesión queda fuera de este widget para no atrapar
/// a la usuaria. Tras cerrar sesión la pila se reconstruye con
/// `pushNamedAndRemoveUntil`, de modo que Atrás no reabre pantallas privadas.
class PrivateRoot extends StatelessWidget {
  const PrivateRoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(canPop: false, child: child);
}
