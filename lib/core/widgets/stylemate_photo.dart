import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Foto real protagonista con placeholder integrado, semántica y reintento.
///
/// Recibe exclusivamente una URL firmada ya autorizada. No construye URLs, no
/// acepta rutas de Storage, no muestra datos técnicos y no inventa fotografías.
class StyleMatePhoto extends StatefulWidget {
  const StyleMatePhoto({
    super.key,
    required this.imageUrl,
    this.semanticLabel = 'Foto propia',
    this.fit = BoxFit.cover,
    this.cacheWidth = 512,
    this.borderRadius = StyleMateTheme.radiusM12,
    this.backgroundColor = StyleMateTheme.complementary,
    this.fallback,
    this.onRetry,
    this.retryLabel = 'Reintentar',
    this.loadingLabel = 'Cargando foto',
    this.errorLabel = 'No se pudo cargar la foto',
    this.emptyLabel = 'Sin foto',
    this.fallbackSemanticLabel,
  });

  final String? imageUrl;
  final String semanticLabel;
  final BoxFit fit;
  final int cacheWidth;
  final double borderRadius;

  /// Fondo bajo la foto cuando no cubre todo el espacio. Es blanco por
  /// defecto para que un PNG con transparencia (fondo removido) no se tiña de
  /// lavanda; las pantallas que necesiten otro tono lo pasan explícitamente.
  final Color backgroundColor;
  final Widget? fallback;
  final VoidCallback? onRetry;
  final String retryLabel;
  final String loadingLabel;
  final String errorLabel;
  final String emptyLabel;
  final String? fallbackSemanticLabel;

  @override
  State<StyleMatePhoto> createState() => _StyleMatePhotoState();
}

class _StyleMatePhotoState extends State<StyleMatePhoto> {
  int _generation = 0;

  bool _isValidUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  Future<void> _retry(String url) async {
    await CachedNetworkImageProvider(url).evict();
    if (!mounted) return;
    setState(() => _generation++);
    widget.onRetry?.call();
  }

  Widget _integratedPlaceholder({
    required IconData icon,
    required String label,
    bool retry = false,
    String? url,
  }) {
    return ColoredBox(
      color: widget.backgroundColor,
      child: Semantics(
        container: true,
        label: label,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight.isFinite
                      ? constraints.maxHeight
                      : 96,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, size: 24, color: StyleMateColors.textPrimary),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: StyleMateColors.textPrimary),
                      ),
                    ),
                    if (retry && url != null)
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: TextButton(
                          onPressed: () => unawaited(_retry(url)),
                          child: Text(widget.retryLabel),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.borderRadius);
    final rawUrl = widget.imageUrl?.trim();
    final url = _isValidUrl(rawUrl) ? rawUrl! : null;
    final hasUrl = url != null && url.isNotEmpty;

    return Semantics(
      container: true,
      image: true,
      label: widget.semanticLabel,
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: widget.backgroundColor,
          child: SizedBox.expand(
            child: !hasUrl
                ? (widget.fallback != null
                      ? Semantics(
                          label:
                              widget.fallbackSemanticLabel ?? widget.emptyLabel,
                          child: widget.fallback!,
                        )
                      : _integratedPlaceholder(
                          icon: Icons.image_outlined,
                          label: widget.emptyLabel,
                        ))
                : CachedNetworkImage(
                    key: ValueKey<String>('stylemate-photo-$url-$_generation'),
                    imageUrl: url,
                    fit: widget.fit,
                    memCacheWidth: widget.cacheWidth,
                    maxWidthDiskCache: widget.cacheWidth,
                    fadeInDuration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : StyleMateTheme.motionFast,
                    // Indicador estático y discreto (sin animación infinita:
                    // un spinner impediría estabilizar la interfaz en pruebas).
                    placeholder: (_, _) => Semantics(
                      label: widget.loadingLabel,
                      child: Center(
                        child: Icon(
                          Icons.image_outlined,
                          size: 22,
                          color: StyleMateColors.textSecondary.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ),
                    errorWidget: (_, _, _) => _integratedPlaceholder(
                      icon: Icons.broken_image_outlined,
                      label: widget.errorLabel,
                      retry: true,
                      url: url,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
