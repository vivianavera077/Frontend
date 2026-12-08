import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';

/// Tarjeta destacada para una prenda propia: foto, título, subtítulo y acción.
///
/// Reutilizable en pantalla de detalle, resultados y galerías editoriales.
class StyleMateGarmentHero extends StatelessWidget {
  const StyleMateGarmentHero({
    super.key,
    required this.imageUrl,
    required this.titulo,
    this.subtitulo,
    this.etiqueta,
    this.onTap,
    this.semanticLabel,
  });

  final String? imageUrl;
  final String titulo;
  final String? subtitulo;
  final String? etiqueta;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: semanticLabel ?? titulo,
      child: StyleMateCard(
        onTap: onTap,
        padding: const EdgeInsets.all(StyleMateTheme.spaceM12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
                child: StyleMatePhoto(
                  imageUrl: imageUrl,
                  semanticLabel: 'Foto propia de $titulo',
                  fit: BoxFit.cover,
                  cacheWidth: 512,
                ),
              ),
            ),
            const SizedBox(height: StyleMateTheme.spaceS8),
            if ((etiqueta ?? '').isNotEmpty) ...<Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: StyleMateTheme.secondary,
                  borderRadius: BorderRadius.circular(StyleMateTheme.radiusPill),
                ),
                child: Text(
                  etiqueta!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
              const SizedBox(height: StyleMateTheme.spaceS8),
            ],
            Text(
              titulo,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: StyleMateTheme.contrast,
                    fontWeight: FontWeight.w600,
                  ),
              softWrap: true,
            ),
            if ((subtitulo ?? '').isNotEmpty) ...<Widget>[
              const SizedBox(height: StyleMateTheme.spaceXs4),
              Text(
                subtitulo!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: StyleMateColors.textSecondary,
                    ),
                softWrap: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
