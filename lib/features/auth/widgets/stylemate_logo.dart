import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Logotipo oficial `assets/images/StyleMate.png`, intacto y proporción 3:2.
///
/// No se sustituye por icono, texto, rectángulo oscuro ni asset nuevo. El error
/// de carga se hace visible; la app sigue funcionando.
class StyleMateLogo extends StatelessWidget {
  const StyleMateLogo({super.key, this.width = 168});

  final double width;
  static const String assetPath =
      'assets/images/stylemate_logo_oficial_transparente.png';

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      assetPath,
      width: width,
      height: width / StyleMateConstants.logoAspectRatio,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) => Semantics(
        image: true,
        label: 'Logo StyleMate no disponible',
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: width, minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.image_not_supported_outlined,
                color: StyleMateTheme.contrast,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Logo StyleMate no disponible',
                  style: Theme.of(context).textTheme.bodySmall,
                  softWrap: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      image: true,
      label: 'StyleMate',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: logo,
      ),
    );
  }
}
