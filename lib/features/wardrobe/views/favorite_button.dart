// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/favorite_view_model.dart';

/// Corazón interactivo de RF-212, reutilizado en P11 y P15.
///
/// Conserva tamaño, color y posición del icono ya aprobado en TASK-009:
/// `flutter.Icons.favorite` / `flutter.Icons.favorite_border`, morado cuando
/// está marcada y gris cuando no. Mantiene su propio ViewModel para que un
/// fallo de red revierta el estado sin duplicar el toggle.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.garmentService,
    required this.uid,
    required this.garment,
    this.onUpdated,
    this.showLabel = false,
  });

  final GarmentService garmentService;
  final String uid;
  final Garment garment;
  final void Function(Garment garment)? onUpdated;
  final bool showLabel;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  late final FavoriteViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = FavoriteViewModel(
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
  void didUpdateWidget(covariant FavoriteButton oldWidget) {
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

  Future<void> _toggle() async {
    final ok = await _vm.toggle();
    if (!ok && mounted && _vm.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey<String>('favorite-error'),
          content: Text(_vm.errorMessage ?? WardrobeMessages.favoriteError),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorite = _vm.esFavorita;
    final loading = _vm.isLoading;
    final color = favorite ? StyleMateTheme.accent : StyleMateTheme.contrast;
    final icon = favorite
        ? flutter.Icons.favorite
        : flutter.Icons.favorite_border;

    final heart = Semantics(
      toggled: favorite,
      label: favorite
          ? 'Quitar esta prenda de favoritas'
          : 'Marcar esta prenda como favorita',
      child: SizedBox(
        width: StyleMateTheme.minTapTarget,
        height: StyleMateTheme.minTapTarget,
        child: IconButton(
          key: const ValueKey<String>('favorite-toggle'),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          visualDensity: VisualDensity.standard,
          iconSize: 24,
          color: color,
          tooltip: favorite ? 'Quitar de favoritas' : 'Marcar como favorita',
          onPressed: loading ? null : _toggle,
          icon: loading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              : Icon(icon, color: color),
        ),
      ),
    );

    if (!widget.showLabel) {
      return heart;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        heart,
        const SizedBox(width: 8),
        Text(
          favorite ? 'Favorita' : 'No favorita',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
      ],
    );
  }
}
