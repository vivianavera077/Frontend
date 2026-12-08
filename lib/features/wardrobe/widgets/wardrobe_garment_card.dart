// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';

/// Tarjeta minimalista de prenda en cuadrícula de 2 columnas (TASK-105).
///
/// Fondo blanco puro, bordes redondeados (16px), sombra sutil, 70% imagen con
/// ClipRRect superior y 30% metadatos con nombre, menú modal de 3 puntitos,
/// color y estado disponible compacto.
class WardrobeGarmentCard extends StatelessWidget {
  const WardrobeGarmentCard({
    super.key,
    required this.garment,
    required this.garmentService,
    required this.uid,
    this.isFeatured = false,
    this.onVerDetalle,
    this.onVerFoto,
    this.onEditar,
    this.onCambiarDisponibilidad,
    this.onDarDeBaja,
  });

  final Garment garment;
  final GarmentService garmentService;
  final String uid;
  final bool isFeatured;
  final void Function(Garment)? onVerDetalle;

  /// TASK-137: tocar la foto abre el visor en grande; el resto de la tarjeta
  /// (favorita, menú de acciones) conserva su comportamiento.
  final void Function(Garment)? onVerFoto;
  final void Function(Garment)? onEditar;
  final void Function(Garment)? onCambiarDisponibilidad;
  final void Function(Garment)? onDarDeBaja;

  @override
  Widget build(BuildContext context) {
    final label = garment.nombreEtiqueta ?? garment.categoria;
    final categoryLabel = GarmentFormState.etiqueta(garment.categoria);
    final colorName =
        garment.color ?? garment.colorDominante ?? 'Color no indicado';
    final swatch = _swatchColor(garment.color, garment.colorDominante);

    return Semantics(
      container: true,
      label: 'Prenda $label, $categoryLabel',
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 70% superior para la imagen con esquinas redondeadas
            Expanded(
              flex: 70,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    StyleMatePhoto(
                      imageUrl: garment.photoUrl,
                      semanticLabel: 'Foto propia de $label',
                      cacheWidth: 512,
                      // TASK-142: la prenda completa, sin recortar patas ni
                      // extremos, sobre un fondo neutro claro.
                      fit: BoxFit.contain,
                      backgroundColor: const Color(0xFFF7F4FA),
                    ),
                    if (onVerFoto != null)
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: 'Ver foto de $label en grande',
                          child: GestureDetector(
                            key: ValueKey<String>(
                              'garment-photo-${garment.id}',
                            ),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onVerFoto!(garment),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: FavoriteButton(
                        garmentService: garmentService,
                        uid: uid,
                        garment: garment,
                        onUpdated: null,
                        showLabel: false,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 30% inferior para metadatos y acciones
            Expanded(
              flex: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    // Fila 1: Nombre de la prenda + 3 puntitos
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4A148C),
                              height: 1.2,
                            ),
                          ),
                        ),
                        _ActionMenuButton(
                          garment: garment,
                          onVerDetalle: onVerDetalle,
                          onEditar: onEditar,
                          onCambiarDisponibilidad: onCambiarDisponibilidad,
                          onDarDeBaja: onDarDeBaja,
                        ),
                      ],
                    ),
                    // Fila 2: Muestra cromática y nombre de color
                    Row(
                      children: <Widget>[
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: swatch,
                            shape: BoxShape.circle,
                            border: _isLight(swatch)
                                ? Border.all(
                                    color: Colors.grey.shade400,
                                    width: 1,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            colorName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: Colors.grey[700],
                              height: 1.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    // Fila 3: Estado de disponibilidad compacto
                    _buildDisponibilidadTag(garment),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisponibilidadTag(Garment garment) {
    final disp = garment.disponibilidad;
    final isDisponible = disp == Disponibilidad.disponible;
    final textColor = isDisponible
        ? Colors.green[700]!
        : _disponibilidadColor(disp);

    return Text(
      garment.disponibilidadEtiqueta,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Color _swatchColor(String? color, String? colorDominante) {
    final id = color ?? colorDominante;
    if (id == null) {
      return StyleMateTheme.muted;
    }
    final swatch =
        ProfilePreferenceCatalog.colorSwatches[id.trim().toLowerCase()];
    return swatch ?? const Color(0xFF4A148C);
  }

  bool _isLight(Color c) => c.computeLuminance() > 0.5;

  Color _disponibilidadColor(String value) {
    switch (value) {
      case Disponibilidad.lavanderia:
        return const Color(0xFF1565C0);
      case Disponibilidad.prestada:
        return const Color(0xFFE65100);
      case Disponibilidad.guardadaTemporada:
        return const Color(0xFF6A1B9A);
      default:
        return Colors.grey[700]!;
    }
  }
}

/// Menú de 3 puntitos que abre showModalBottomSheet con las 4 acciones (TASK-105).
class _ActionMenuButton extends StatelessWidget {
  const _ActionMenuButton({
    required this.garment,
    this.onVerDetalle,
    this.onEditar,
    this.onCambiarDisponibilidad,
    this.onDarDeBaja,
  });

  final Garment garment;
  final void Function(Garment)? onVerDetalle;
  final void Function(Garment)? onEditar;
  final void Function(Garment)? onCambiarDisponibilidad;
  final void Function(Garment)? onDarDeBaja;

  void _showOptions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  flutter.Icons.visibility_outlined,
                  color: Color(0xFF4A148C),
                  size: 22,
                ),
                title: const Text(
                  'Ver detalle',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2E1A47),
                  ),
                ),
                onTap: () {
                  Navigator.of(bottomSheetContext).pop();
                  onVerDetalle?.call(garment);
                },
              ),
              ListTile(
                leading: const Icon(
                  flutter.Icons.edit_outlined,
                  color: Color(0xFF4A148C),
                  size: 22,
                ),
                title: const Text(
                  'Editar',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2E1A47),
                  ),
                ),
                onTap: () {
                  Navigator.of(bottomSheetContext).pop();
                  onEditar?.call(garment);
                },
              ),
              ListTile(
                leading: const Icon(
                  flutter.Icons.sync_outlined,
                  color: Color(0xFF4A148C),
                  size: 22,
                ),
                title: const Text(
                  'Cambiar disponibilidad',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2E1A47),
                  ),
                ),
                onTap: () {
                  Navigator.of(bottomSheetContext).pop();
                  onCambiarDisponibilidad?.call(garment);
                },
              ),
              ListTile(
                leading: const Icon(
                  flutter.Icons.delete_outline,
                  color: Colors.redAccent,
                  size: 22,
                ),
                title: const Text(
                  'Dar de baja',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.redAccent,
                  ),
                ),
                onTap: () {
                  Navigator.of(bottomSheetContext).pop();
                  onDarDeBaja?.call(garment);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Acciones de la prenda',
      child: SizedBox(
        width: 32,
        height: 32,
        child: IconButton(
          key: ValueKey<String>('garment-menu-${garment.id}'),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          icon: Icon(
            flutter.Icons.more_vert,
            color: Colors.grey[600],
            size: 18,
          ),
          tooltip: 'Acciones de la prenda',
          onPressed: () => _showOptions(context),
        ),
      ),
    );
  }
}
