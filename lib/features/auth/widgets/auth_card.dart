import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_surface.dart';

/// Contenedor informativo; no convierte el formulario completo en panel admin.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.child, this.error = false});

  final Widget child;
  final bool error;

  @override
  Widget build(BuildContext context) => StyleMateSurface(
    padding: const EdgeInsets.all(StyleMateTheme.spaceM12),
    color: error ? StyleMateTheme.secondary : StyleMateTheme.complementary,
    borderColor: error ? StyleMateTheme.error : StyleMateTheme.cardBorder,
    child: child,
  );
}
