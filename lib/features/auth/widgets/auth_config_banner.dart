import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Aviso de configuración pendiente, no error de la persona ni sesión simulada.
class AuthConfigBanner extends StatelessWidget {
  const AuthConfigBanner({super.key});

  static const String title = 'Configuración pendiente';
  static String? get message => SupabaseBootstrap.issueMessage;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StyleMateTheme.secondary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StyleMateTheme.contrast),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.info_outline,
              color: StyleMateTheme.contrast,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
