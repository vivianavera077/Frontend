// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Sección expandible con animación ≤ 200 ms que respeta reducir movimiento.
///
/// El contenido se muestra u oculta con un cruce animado; el ícono rota entre
/// `expand_more` y `expand_less`. Sin controlador de animación explícito.
class StyleMateExpandableSection extends StatefulWidget {
  const StyleMateExpandableSection({
    super.key,
    required this.titulo,
    required this.child,
    this.inicialmenteExpandida = false,
    this.semanticLabel,
  });

  final String titulo;
  final Widget child;
  final bool inicialmenteExpandida;
  final String? semanticLabel;

  @override
  State<StyleMateExpandableSection> createState() =>
      _StyleMateExpandableSectionState();
}

class _StyleMateExpandableSectionState
    extends State<StyleMateExpandableSection> {
  bool _expandida = false;

  @override
  void initState() {
    super.initState();
    _expandida = widget.inicialmenteExpandida;
  }

  Duration _duracion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : StyleMateTheme.motionStandard;

  @override
  Widget build(BuildContext context) {
    final expandida = _expandida;
    final duracion = _duracion(context);

    return Semantics(
      container: true,
      label: widget.semanticLabel ?? widget.titulo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            button: true,
            label: widget.titulo,
            hint:
                expandida ? 'Contraer ${widget.titulo}' : 'Expandir ${widget.titulo}',
            child: InkWell(
              borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
              onTap: () => setState(() => _expandida = !_expandida),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                decoration: BoxDecoration(
                  color: StyleMateTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
                  border: Border.all(
                    color: StyleMateTheme.line,
                    width: StyleMateTheme.borderWidth,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.titulo,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: StyleMateTheme.contrast,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedCrossFade(
                      duration: duracion,
                      firstChild: const Icon(
                        flutter.Icons.expand_more,
                        size: 20,
                        color: StyleMateTheme.primary,
                      ),
                      secondChild: const Icon(
                        flutter.Icons.expand_less,
                        size: 20,
                        color: StyleMateTheme.primary,
                      ),
                      crossFadeState: expandida
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: duracion,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: StyleMateTheme.spaceS8),
              child: widget.child,
            ),
            crossFadeState: expandida
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
          ),
        ],
      ),
    );
  }
}
