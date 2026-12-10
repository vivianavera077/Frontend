// TASK-101-FE — Piezas de presentación del flujo «Registrar prenda».
//
// Capa de UI pura: reciben datos y devuelven widgets. Toda la lógica, la
// validación y la persistencia siguen viviendo en `RegisterViewModel`.

import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/register/register_motifs.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

/// Cabecera editorial de cada etapa: logo oficial en la primera, título serif
/// sobrio y subtítulo legible. Respeta siempre el `TextScaler` del sistema.
class RegisterStageHeader extends StatelessWidget {
  const RegisterStageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.showLogo = false,
    this.underline = false,
  });

  final String title;
  final String subtitle;
  final bool showLogo;
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle =
        (theme.textTheme.headlineSmall ?? StyleMateTypography.typeDisplayM)
            .copyWith(
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
              height: 1.22,
            );
    final visibleSubtitle = subtitle.trim();
    return Semantics(
      container: true,
      header: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showLogo) ...<Widget>[
            const StyleMateLogo(width: 124),
            const SizedBox(height: 22),
          ],
          Text(title, softWrap: true, style: titleStyle),
          if (underline) ...<Widget>[
            const SizedBox(height: 6),
            ExcludeSemantics(
              child: Container(
                width: 64,
                height: 4,
                decoration: BoxDecoration(
                  color: StyleMateColors.smPink.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
          if (visibleSubtitle.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              visibleSubtitle,
              softWrap: true,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: StyleMateTheme.muted,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Indicador de tres pasos. No es navegable: evita saltarse la categoría o
/// guardar sin recorrer el formulario. En modo compacto se muestran solo los
/// números, para convivir en una fila con el logo sin contraste visual extra.
class RegisterStepIndicator extends StatelessWidget {
  const RegisterStepIndicator({
    super.key,
    required this.active,
    this.compact = false,
  });

  /// Índice activo: 0 = La pieza, 1 = Detalles, 2 = Estilo de vida.
  final int active;

  /// Sin etiquetas y con círculos reducidos; pensado para ir al lado del logo.
  final bool compact;

  static const List<String> labels = <String>[
    'La pieza',
    'Detalles',
    'Estilo de vida',
  ];

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    final circle = compact ? 20.0 : 26.0;
    return Semantics(
      container: true,
      label: 'Paso ${active + 1} de 3: ${labels[active]}, activo',
      child: Stack(
        alignment: Alignment.topCenter,
        children: <Widget>[
          // Las líneas van detrás de los círculos: así cada etiqueta recibe
          // un tercio del ancho y puede envolverse con fuente escalada al
          // 200 % sin desbordar a 320 dp. No reciben foco ni semántica.
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _StepLinesPainter(
                    active: active,
                    radius: circle / 2,
                  ),
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var i = 0; i < labels.length; i++)
                Expanded(child: _step(i, labelStyle, circle)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _step(int i, TextStyle? baseStyle, double circle) => Semantics(
    label: 'Paso ${i + 1} de 3: ${labels[i]}${i == active ? ', activo' : ''}',
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: circle,
            height: circle,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == active
                  ? StyleMateTheme.primary
                  : StyleMateTheme.complementary,
              border: Border.all(
                color: i <= active
                    ? StyleMateTheme.primary
                    : StyleMateTheme.line,
                width: 2,
              ),
            ),
            child: Center(
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w700,
                  color: i == active
                      ? StyleMateTheme.complementary
                      : StyleMateTheme.muted,
                ),
              ),
            ),
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              labels[i],
              textAlign: TextAlign.center,
              softWrap: true,
              style: (baseStyle ?? const TextStyle(fontSize: 12)).copyWith(
                color: i == active
                    ? StyleMateTheme.contrast
                    : StyleMateTheme.muted,
                fontWeight: i == active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Conectores entre los tres círculos del indicador. Dibujados en local,
/// sin semántica ni foco; el color solo acompaña al paso activo.
class _StepLinesPainter extends CustomPainter {
  const _StepLinesPainter({required this.active, this.radius = 13});

  final int active;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final centers = <double>[
      size.width / 6,
      size.width / 2,
      size.width * 5 / 6,
    ];
    for (var i = 0; i < centers.length - 1; i++) {
      canvas.drawLine(
        Offset(centers[i], radius),
        Offset(centers[i + 1], radius),
        Paint()
          ..color = i < active ? StyleMateTheme.primary : StyleMateTheme.line
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StepLinesPainter oldDelegate) =>
      oldDelegate.active != active || oldDelegate.radius != radius;
}

/// Superficie suave y poco pesada para agrupar campos sin sombras apiladas.
class RegisterSectionCard extends StatelessWidget {
  const RegisterSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: StyleMateTheme.complementary.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: StyleMateTheme.line.withValues(alpha: 0.7)),
    ),
    child: child,
  );
}

/// Foto real en marco redondeado con sombra única. El tamaño se adapta a la
/// proporción real de la imagen (vertical u horizontal) dentro de un ancho
/// disponible y una altura máxima; el marco dibujado es opcional.
class RegisterPhotoFrame extends StatefulWidget {
  const RegisterPhotoFrame({
    super.key,
    required this.photo,
    required this.label,
    this.gold = false,
    this.height = 208,
    this.fit = BoxFit.cover,
    this.showFrame = true,
  });

  final PreparedPhoto photo;
  final String label;
  final bool gold;

  /// Altura máxima; el ancho se calcula con la proporción real de la foto.
  final double height;
  final BoxFit fit;
  final bool showFrame;

  @override
  State<RegisterPhotoFrame> createState() => _RegisterPhotoFrameState();
}

class _RegisterPhotoFrameState extends State<RegisterPhotoFrame> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _aspect;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolverProporcion();
  }

  @override
  void didUpdateWidget(covariant RegisterPhotoFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.signedUrl != widget.photo.signedUrl ||
        oldWidget.photo.bytes != widget.photo.bytes) {
      _soltar();
      _resolverProporcion();
    }
  }

  void _soltar() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    _stream = null;
    _listener = null;
  }

  /// Obtiene ancho/alto reales de la foto para no dejar franjas blancas en una
  /// imagen vertical. Si no se puede resolver, se usa 4:3 como respaldo.
  void _resolverProporcion() {
    if (_listener != null) {
      return;
    }
    final bytes = widget.photo.bytes;
    final url = widget.photo.signedUrl.trim();
    final ImageProvider provider;
    if (bytes != null) {
      provider = MemoryImage(bytes);
    } else if (url.isNotEmpty) {
      provider = CachedNetworkImageProvider(url);
    } else {
      return;
    }
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, _) {
      if (!mounted) {
        return;
      }
      final aspect = info.image.width / info.image.height;
      if (_aspect == null || (_aspect! - aspect).abs() > 0.001) {
        setState(() => _aspect = aspect);
      }
    }, onError: (_, _) {});
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  @override
  void dispose() {
    _soltar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final aspect = _aspect ?? 4 / 3;
        var width = maxWidth;
        var height = width / aspect;
        if (height > widget.height) {
          height = widget.height;
          width = height * aspect;
        }
        return Center(
          child: Semantics(
            container: true,
            image: true,
            label: widget.label,
            child: Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: StyleMateTheme.contrast.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: StyleMatePhoto(
                      imageUrl: widget.photo.signedUrl,
                      semanticLabel: widget.label,
                      cacheWidth: 512,
                      borderRadius: 20,
                      fit: widget.fit,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  if (widget.showFrame)
                    ExcludeSemantics(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: RegisterPhotoFramePainter(gold: widget.gold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Área de foto vacía del registro (TASK-161/TASK-190): marco punteado dorado
/// con esquinas Old Money, perchero y una indicación de lo que detectará la IA.
/// Solo presentación; los botones de origen viven fuera.
class RegisterPhotoPlaceholder extends StatelessWidget {
  const RegisterPhotoPlaceholder({super.key, this.height = 260});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          'Sin foto. Sube una foto para detectar categoría y color, o elige '
          'una de la galería.',
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: CustomPaint(
          painter: const _MarcoPunteadoPainter(),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.checkroom_outlined,
                  size: 46,
                  color: StyleMateColors.oldMoneyGold,
                ),
                SizedBox(height: 10),
                Text(
                  'Sube una foto para detectar categoría y color',
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: StyleMateColors.oldMoneyMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Borde punteado dorado con esquinas sólidas del área de foto vacía.
class _MarcoPunteadoPainter extends CustomPainter {
  const _MarcoPunteadoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final rect = (Offset.zero & size).deflate(12);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(16)));
    final paint = Paint()
      ..color = StyleMateColors.oldMoneyGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = true;
    const guion = 7.0;
    const hueco = 5.0;
    for (final metrica in path.computeMetrics()) {
      var distancia = 0.0;
      while (distancia < metrica.length) {
        final fin = math.min(distancia + guion, metrica.length);
        canvas.drawPath(metrica.extractPath(distancia, fin), paint);
        distancia = fin + hueco;
      }
    }
    // Esquinas doradas: pequeños ángulos rectos en las cuatro puntas.
    final esquina = Paint()
      ..color = StyleMateColors.oldMoneyGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    const largo = 18.0;
    final izquierda = rect.left;
    final derecha = rect.right;
    final arriba = rect.top;
    final abajo = rect.bottom;
    for (final trazo in <Path>[
      Path()
        ..moveTo(izquierda + largo, arriba)
        ..lineTo(izquierda, arriba)
        ..lineTo(izquierda, arriba + largo),
      Path()
        ..moveTo(derecha - largo, arriba)
        ..lineTo(derecha, arriba)
        ..lineTo(derecha, arriba + largo),
      Path()
        ..moveTo(izquierda, abajo - largo)
        ..lineTo(izquierda, abajo)
        ..lineTo(izquierda + largo, abajo),
      Path()
        ..moveTo(derecha - largo, abajo)
        ..lineTo(derecha, abajo)
        ..lineTo(derecha, abajo - largo),
    ]) {
      canvas.drawPath(trazo, esquina);
    }
  }

  @override
  bool shouldRepaint(covariant _MarcoPunteadoPainter oldDelegate) => false;
}

/// Chip de categoría del registro (TASK-161): seleccionado en morado con texto
/// blanco. Conserva el valor del catálogo y la misma acción de selección.
class RegisterCategoryChip extends StatelessWidget {
  const RegisterCategoryChip({
    super.key,
    required this.value,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String value;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: ChoiceChip(
        key: ValueKey<String>(value),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? Colors.white : StyleMateTheme.contrast,
          ),
        ),
        selected: selected,
        onSelected: onSelected,
        showCheckmark: false,
        backgroundColor: StyleMateTheme.complementary,
        selectedColor: StyleMateTheme.primary,
        side: BorderSide(
          color: selected ? StyleMateTheme.primary : StyleMateTheme.line,
          width: selected ? 1.5 : 1,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
    );
  }
}

/// CTA del registro (TASK-108/TASK-161/TASK-190).
///
/// Conserva `StyleMateButton` como widget real, de modo que etiquetas, claves,
/// semántica y doble envío sigan siendo los del componente único aprobado. El
/// acabado Old Money es una píldora con degradado dorado y texto oscuro.
class RegisterGradientButton extends StatelessWidget {
  const RegisterGradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.icon,
    this.trailingIcon,
    this.semanticLabel,
    this.gold = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final IconData? icon;
  final IconData? trailingIcon;
  final String? semanticLabel;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radio = BorderRadius.circular(999);
    final colorTexto = enabled
        ? StyleMateColors.onActionPrimary
        : StyleMateTheme.disabledForeground;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gold
                    ? const <Color>[
                        StyleMateColors.smLavender,
                        StyleMateColors.oldMoneyGold,
                      ]
                    : const <Color>[
                        StyleMateTheme.primary,
                        StyleMateTheme.primary,
                      ],
              )
            : null,
        color: enabled ? null : StyleMateTheme.disabledBackground,
        borderRadius: radio,
        border: Border.all(
          color: enabled ? StyleMateColors.oldMoneyGold : StyleMateTheme.line,
          width: 1.2,
        ),
      ),
      child: ClipRRect(
        borderRadius: radio,
        child: StyleMateButton(
          key: buttonKey,
          label: label,
          onPressed: onPressed,
          icon: icon,
          trailingIcon: trailingIcon,
          semanticLabel: semanticLabel ?? label,
          backgroundColor: Colors.transparent,
          foregroundColor: colorTexto,
          borderColor: Colors.transparent,
          expand: true,
          minimumSize: const Size(48, 58),
          textStyle: TextStyle(
            fontFamily: StyleMateTheme.kFontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: colorTexto,
          ),
        ),
      ),
    );
  }
}

/// Sello de confirmación dibujado en local, sin imágenes remotas ni rebote.
class RegisterConfirmSeal extends StatelessWidget {
  const RegisterConfirmSeal({super.key, this.size = 78});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: const RegisterSealPainter()),
    ),
  );
}

/// Lista desplegable anclada al campo: el menú se superpone en la misma
/// ubicación (sin hoja emergente ni expansión que empuje el contenido). Los
/// nombres usan la tipografía confirmada del menú de 3 puntos del armario.
class RegisterAnchoredDropdown extends StatelessWidget {
  const RegisterAnchoredDropdown({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.ids,
    required this.etiqueta,
    required this.seleccionado,
    required this.alternar,
    this.vacio = 'Elegir opción',
  });

  final Key fieldKey;
  final String label;
  final List<String> ids;
  final String Function(String id) etiqueta;
  final bool Function(String id) seleccionado;
  final void Function(String id) alternar;
  final String vacio;

  Future<void> _abrir(BuildContext campoContext) async {
    final caja = campoContext.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(campoContext).context.findRenderObject() as RenderBox?;
    if (caja == null || overlay == null) return;
    final origen = caja.localToGlobal(Offset.zero, ancestor: overlay);
    final posicion = RelativeRect.fromRect(
      Rect.fromLTWH(
        origen.dx,
        origen.dy + caja.size.height + 4,
        caja.size.width,
        0,
      ),
      Offset.zero & overlay.size,
    );
    final elegido = await showMenu<String>(
      context: campoContext,
      position: posicion,
      color: StyleMateTheme.complementary,
      surfaceTintColor: StyleMateTheme.complementary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
        side: const BorderSide(color: StyleMateTheme.line),
      ),
      items: <PopupMenuEntry<String>>[
        for (final id in ids)
          PopupMenuItem<String>(
            key: ValueKey<String>('register-opcion-$id'),
            value: id,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    etiqueta(id),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
                if (seleccionado(id))
                  const Icon(
                    Icons.check,
                    size: 18,
                    color: StyleMateTheme.primary,
                  ),
              ],
            ),
          ),
      ],
    );
    if (elegido != null) {
      alternar(elegido);
    }
  }

  @override
  Widget build(BuildContext context) {
    final elegidos = <String>[
      for (final id in ids)
        if (seleccionado(id)) etiqueta(id),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$label:',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        const SizedBox(height: 8),
        Builder(
          key: fieldKey,
          builder: (campoContext) => InkWell(
            borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
            onTap: () => _abrir(campoContext),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: StyleMateTheme.complementary,
                borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
                border: Border.all(color: StyleMateTheme.line),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      elegidos.isEmpty ? vacio : elegidos.join(', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: elegidos.isEmpty
                            ? StyleMateTheme.muted
                            : StyleMateTheme.contrast,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more, color: StyleMateTheme.primary),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Selector de color en rueda: círculo con centro blanco, selector, muestra con
/// nombre legible y espectro de tono. Se abre como superposición y devuelve el
/// color elegido. Nunca muestra un código HEX.
Future<Color?> showRegisterColorWheel(
  BuildContext context, {
  Color inicial = const Color(0xFF8B5CF6),
}) {
  return showDialog<Color>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => RegisterColorWheelDialog(inicial: inicial),
  );
}

class RegisterColorWheelDialog extends StatefulWidget {
  const RegisterColorWheelDialog({super.key, required this.inicial});

  final Color inicial;

  @override
  State<RegisterColorWheelDialog> createState() =>
      _RegisterColorWheelDialogState();
}

class _RegisterColorWheelDialogState extends State<RegisterColorWheelDialog> {
  static const Color _fondo = StyleMateColors.smDeepPurple;
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.inicial);
  }

  void _cambiar(HSVColor nuevo) {
    setState(() => _hsv = nuevo);
  }

  void _enRueda(Offset local, double lado) {
    final centro = Offset(lado / 2, lado / 2);
    final delta = local - centro;
    var angulo = math.atan2(delta.dy, delta.dx) * 180 / math.pi;
    if (angulo < 0) angulo += 360;
    _cambiar(
      _hsv
          .withHue(angulo)
          .withSaturation((delta.distance / (lado / 2)).clamp(0.0, 1.0)),
    );
  }

  void _fijarTono(Offset local, double ancho) {
    _cambiar(_hsv.withHue((local.dx / ancho).clamp(0.0, 1.0) * 360));
  }

  @override
  Widget build(BuildContext context) {
    const texto = Colors.white;
    final elegido = _hsv.toColor();
    return Dialog(
      backgroundColor: _fondo,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Paleta de color',
                    style: TextStyle(
                      color: texto,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: texto),
                ),
              ],
            ),
            Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final lado = math.min(constraints.maxWidth, 200.0);
                  return GestureDetector(
                    key: const ValueKey<String>('register-color-wheel'),
                    onTapDown: (d) => _enRueda(d.localPosition, lado),
                    onPanDown: (d) => _enRueda(d.localPosition, lado),
                    onPanUpdate: (d) => _enRueda(d.localPosition, lado),
                    child: CustomPaint(
                      size: Size.square(lado),
                      painter: _ColorWheelPainter(hsv: _hsv),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              key: const ValueKey<String>('register-color-wheel-preview'),
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: elegido,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    nombreColorAproximado(elegido),
                    key: const ValueKey<String>('register-color-wheel-name'),
                    style: const TextStyle(
                      color: texto,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                key: const ValueKey<String>('register-color-spectrum'),
                onTapDown: (d) =>
                    _fijarTono(d.localPosition, constraints.maxWidth),
                onPanDown: (d) =>
                    _fijarTono(d.localPosition, constraints.maxWidth),
                onPanUpdate: (d) =>
                    _fijarTono(d.localPosition, constraints.maxWidth),
                child: Container(
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      colors: <Color>[
                        for (var i = 0; i <= 360; i += 30)
                          HSVColor.fromAHSV(1, i % 360.0, 1, 1).toColor(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancelar',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StyleMateButton(
                    key: const ValueKey<String>('register-color-wheel-use'),
                    label: 'Elegir color',
                    onPressed: () => Navigator.of(context).pop(elegido),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  const _ColorWheelPainter({required this.hsv});

  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final radio = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: centro, radius: radio);
    canvas.drawCircle(
      centro,
      radio,
      Paint()
        ..shader = SweepGradient(
          colors: <Color>[
            for (var i = 0; i <= 360; i += 20)
              HSVColor.fromAHSV(1, i % 360.0, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      centro,
      radio,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Colors.white, Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    final angulo = hsv.hue * math.pi / 180;
    final pos =
        centro +
        Offset(math.cos(angulo), math.sin(angulo)) * radio * hsv.saturation;
    canvas.drawCircle(
      pos,
      9,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      pos,
      10.5,
      Paint()
        ..color = Colors.black38
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) =>
      oldDelegate.hsv != hsv;
}
