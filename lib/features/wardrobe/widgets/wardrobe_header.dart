import 'package:material_ui/material_ui.dart';

/// Header minimalista de «Mi armario» (TASK-105).
///
/// Encabezado centrado con fondo blanco puro, logo oficial en tamaño contenido
/// (68px), título en morado oscuro elegante y subtítulo en gris suave.
class WardrobeHeader extends StatelessWidget {
  const WardrobeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      label: 'Mi armario',
      child: Container(
        width: double.infinity,
        color: Colors.white,
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Image.asset(
              'assets/images/StyleMate.png',
              height: 68,
              fit: BoxFit.contain,
              semanticLabel: 'Logo StyleMate',
            ),
            const SizedBox(height: 12),
            const Text(
              'Mi armario',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4A148C),
                letterSpacing: 0.2,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tu colección personal, siempre contigo',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Colors.grey[600],
                height: 1.4,
              ),
              softWrap: true,
            ),
          ],
        ),
      ),
    );
  }
}
