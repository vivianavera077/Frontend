import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

/// Puente visual mientras se decide el destino según la sesión persistida.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 412),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Semantics(
                  label: 'Preparando tu sesión',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const StyleMateLogo(width: 180),
                      const SizedBox(height: 24),
                      Text(
                        StyleMateConstants.appTagline,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 24),
                      const StyleMateLoading(message: 'Preparando tu sesión…'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
