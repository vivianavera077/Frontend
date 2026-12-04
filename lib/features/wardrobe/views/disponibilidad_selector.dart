// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/disponibilidad_view_model.dart';

/// Selector compacto de disponibilidad (RF-217), reutilizado en P11 y P15.
///
/// No mueve el corazón ni los botones ya aprobados: es una_chip adicional con
/// la etiqueta del estado actual. Mantiene su propio ViewModel para revertir el
/// valor ante un fallo de red y evitar un doble envío mientras está en vuelo.
class DisponibilidadSelector extends StatefulWidget {
  const DisponibilidadSelector({
    super.key,
    required this.garmentService,
    required this.uid,
    required this.garment,
    this.onUpdated,
  });

  final GarmentService garmentService;
  final String uid;
  final Garment garment;
  final void Function(Garment garment)? onUpdated;

  @override
  State<DisponibilidadSelector> createState() => _DisponibilidadSelectorState();
}

class _DisponibilidadSelectorState extends State<DisponibilidadSelector> {
  late final DisponibilidadViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = DisponibilidadViewModel(
      garmentService: widget.garmentService,
      uid: widget.uid,
      initialGarment: widget.garment,
      onUpdated: widget.onUpdated,
    );
    _vm.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant DisponibilidadSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.garment != widget.garment) {
      _vm.updateGarment(widget.garment);
    }
  }

  @override
  void dispose() {
    _vm.removeListener(_onChanged);
    _vm.dispose();
    super.dispose();
  }

  Future<void> _cambiar(String valor) async {
    final ok = await _vm.cambiar(valor);
    if (!ok && mounted && _vm.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey<String>('disponibilidad-error'),
          content: Text(
            _vm.errorMessage ?? WardrobeMessages.disponibilidadError,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final etiqueta = _vm.etiqueta;
    final cargando = _vm.isLoading;
    final disponible = Disponibilidad.esDisponible(_vm.valor);
    final color = disponible ? StyleMateTheme.primary : StyleMateTheme.muted;

    // RF-219(a): distintivo textual legible del estado, con estilo sutil. La
    // clave permite verificarlo en P11 y P15 sin mover el corazón ni «Ver
    // detalles»: el chip sigue en el mismo lugar de siempre.
    final badge = Semantics(
      label: 'Disponibilidad: $etiqueta',
      button: true,
      child: PopupMenuButton<String>(
        key: ValueKey<String>('disponibilidad-menu-${widget.garment.id}'),
        enabled: !cargando,
        tooltip: 'Cambiar disponibilidad',
        color: StyleMateTheme.complementary,
        onSelected: _cambiar,
        itemBuilder: (_) => <PopupMenuEntry<String>>[
          for (final valor in Disponibilidad.valores)
            PopupMenuItem<String>(
              key: ValueKey<String>(
                'disponibilidad-opcion-${widget.garment.id}-$valor',
              ),
              value: valor,
              child: Text(Disponibilidad.etiqueta(valor)),
            ),
        ],
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : StyleMateTheme.motionFast,
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: disponible
                ? StyleMateTheme.secondary
                : StyleMateTheme.disabledBackground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cargando)
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(
                  disponible
                      ? flutter.Icons.check_circle_outline
                      : flutter.Icons.pause_circle_outline,
                  size: 14,
                  color: color,
                ),
              const SizedBox(width: 6),
              Text(
                etiqueta,
                key: ValueKey<String>(
                  'disponibilidad-etiqueta-${widget.garment.id}',
                ),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(width: 2),
              Icon(flutter.Icons.arrow_drop_down, size: 14, color: color),
            ],
          ),
        ),
      ),
    );

    // RF-219(c): recuperar la disponibilidad reutiliza el mismo setter
    // (`setDisponibilidad(..., 'disponible')`) del ViewModel. No toca `activa`
    // ni `photoUrl`: una prenda dada de baja sigue dada de baja.
    if (disponible || cargando) {
      return badge;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        badge,
        const SizedBox(height: 2),
        Semantics(
          button: true,
          label: 'Marcar disponible',
          child: TextButton.icon(
            key: ValueKey<String>('marcar-disponible-${widget.garment.id}'),
            icon: const Icon(flutter.Icons.check_circle_outline, size: 14),
            label: const Text(
              'Marcar disponible',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            onPressed: () => _cambiar(Disponibilidad.disponible),
          ),
        ),
      ],
    );
  }
}
