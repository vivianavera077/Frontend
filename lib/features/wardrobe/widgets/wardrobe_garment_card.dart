// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

/// Tarjeta de prenda en cuadrícula de 2 columnas (TASK-105/TASK-159).
///
/// Fondo blanco, esquinas suaves y sombra mínima. Sobre la foto: chip con el
/// estado real arriba a la izquierda y corazón de favorita arriba a la derecha.
/// Debajo: nombre en negrita junto al menú de 3 puntos, y color con su
/// circulito. Solo presentación: no cambia datos ni acciones.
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
    // TASK-202: misma muestra que el registro y el detalle; nunca morado por
    // defecto para un color libre.
    final swatch = muestraColorPrenda(garment.color, garment.colorDominante);

    return Semantics(
      container: true,
      label: 'Prenda $label, $categoryLabel',
      child: Container(
        decoration: BoxDecoration(
          // TASK-176: tarjeta crema Old Money con borde dorado tenue.
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.35),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: StyleMateColors.oldMoneyText.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Zona superior: foto con las acciones superpuestas.
            Expanded(
              flex: 68,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    StyleMatePhoto(
                      imageUrl: garment.photoUrl,
                      semanticLabel: 'Foto propia de $label',
                      cacheWidth: 512,
                      // TASK-142/159: la prenda completa, sin recortar patas ni
                      // extremos, sobre fondo cálido neutro.
                      fit: BoxFit.contain,
                      backgroundColor: StyleMateColors.oldMoneyPhotoBackground,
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
                    // TASK-173: el chip de estado real ocupa la esquina
                    // superior izquierda. El margen derecho reserva el ancho
                    // del corazón (48 + 2) para que nunca lo invada.
                    Positioned(
                      top: 2,
                      left: 2,
                      right: 54,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: _buildDisponibilidadChip(garment),
                      ),
                    ),
                    // El corazón conserva su esquina superior derecha.
                    Positioned(
                      top: 2,
                      right: 2,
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
            // Zona inferior: nombre en negrita junto al menú de 3 puntos y
            // color con circulito.
            Expanded(
              flex: 32,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 6, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'serif',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: StyleMateColors.oldMoneyText,
                              height: 1.2,
                            ),
                          ),
                        ),
                        // TASK-173: el menú sale de la foto y queda junto al
                        // nombre; conserva sus 4 acciones y su hoja modal.
                        _ActionMenuButton(
                          garment: garment,
                          onVerDetalle: onVerDetalle,
                          onEditar: onEditar,
                          onCambiarDisponibilidad: onCambiarDisponibilidad,
                          onDarDeBaja: onDarDeBaja,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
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
                              color: StyleMateColors.oldMoneyMuted,
                              height: 1.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chip compacto con el estado REAL de la prenda: icono y texto, nunca solo
  /// color (TASK-178). Usa la tipografía de la app y la paleta Old Money:
  /// disponible en dorado suave con texto oscuro; el resto en fondo oscuro
  /// con texto crema. Ambos pares superan contraste 4.5:1.
  Widget _buildDisponibilidadChip(Garment garment) {
    final disp = garment.disponibilidad;
    final isDisponible = disp == Disponibilidad.disponible;
    final fondo = isDisponible
        ? StyleMateColors.oldMoneyGoldSoft
        : StyleMateColors.oldMoneyText;
    final texto = isDisponible
        ? StyleMateColors.oldMoneyText
        : StyleMateColors.oldMoneyCream;

    return Container(
      key: ValueKey<String>('garment-availability-${garment.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
        border: isDisponible
            ? Border.all(color: StyleMateColors.oldMoneyGold)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_disponibilidadIcono(disp), size: 10, color: texto),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              garment.disponibilidadEtiqueta,
              style: TextStyle(
                fontFamily: StyleMateTheme.kFontFamily,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: texto,
                height: 1.1,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  IconData _disponibilidadIcono(String value) {
    switch (value) {
      case Disponibilidad.disponible:
        return flutter.Icons.check;
      case Disponibilidad.lavanderia:
        return flutter.Icons.local_laundry_service_outlined;
      case Disponibilidad.prestada:
        return flutter.Icons.handshake_outlined;
      case Disponibilidad.guardadaTemporada:
        return flutter.Icons.ac_unit;
      default:
        return flutter.Icons.checkroom;
    }
  }

  bool _isLight(Color c) => c.computeLuminance() > 0.5;
}

/// Menú de 3 puntitos que abre showModalBottomSheet con las 4 acciones
/// (TASK-105). TASK-173: se muestra junto al nombre, fuera de la foto.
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
      backgroundColor: StyleMateColors.oldMoneyCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _opcion(
                context: bottomSheetContext,
                icono: flutter.Icons.visibility_outlined,
                texto: 'Ver detalle',
                alTocar: onVerDetalle,
              ),
              _separador(),
              _opcion(
                context: bottomSheetContext,
                icono: flutter.Icons.edit_outlined,
                texto: 'Editar',
                alTocar: onEditar,
              ),
              _separador(),
              _opcion(
                context: bottomSheetContext,
                icono: flutter.Icons.sync_outlined,
                texto: 'Cambiar disponibilidad',
                alTocar: onCambiarDisponibilidad,
              ),
              _separador(),
              _opcion(
                context: bottomSheetContext,
                icono: flutter.Icons.delete_outline,
                texto: 'Dar de baja',
                alTocar: onDarDeBaja,
                destructivo: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Separador sutil de la hoja con el token Old Money.
  Widget _separador() => const Divider(
    height: 1,
    thickness: 1,
    color: StyleMateColors.oldMoneyLine,
    indent: 16,
    endIndent: 16,
  );

  /// Acción de la hoja: textos con la tipografía de la app, iconos dorados y
  /// «Dar de baja» en el color destructivo por significado (TASK-178).
  Widget _opcion({
    required BuildContext context,
    required IconData icono,
    required String texto,
    required void Function(Garment)? alTocar,
    bool destructivo = false,
  }) {
    final colorTexto = destructivo
        ? StyleMateColors.destructive
        : StyleMateColors.oldMoneyText;
    final colorIcono = destructivo
        ? StyleMateColors.destructive
        : StyleMateColors.oldMoneyGold;

    return ListTile(
      leading: Icon(icono, color: colorIcono, size: 22),
      title: Text(
        texto,
        style: TextStyle(
          fontFamily: StyleMateTheme.kFontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: colorTexto,
        ),
      ),
      onTap: () {
        Navigator.of(context).pop();
        alTocar?.call(garment);
      },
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
            color: StyleMateColors.oldMoneyText,
            size: 18,
          ),
          tooltip: 'Acciones de la prenda',
          onPressed: () => _showOptions(context),
        ),
      ),
    );
  }
}
