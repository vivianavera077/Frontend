// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
// Ancho máximo lo proporciona StyleMateScreen.
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/core/widgets/stylemate_app_bar.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/views/deactivate_confirmation_dialog.dart';
import 'package:stylemate/features/wardrobe/views/disponibilidad_selector.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P15 — Ficha de una prenda propia (RF-207/208/209 + RF-210/211/212).
///
/// Recibe un [Garment] ya recuperado por `listMine` con `Garment.columns`: la
/// consulta usa RLS de la usuaria, por lo que aquí no se consulta ni se muestra
/// ninguna prenda ajena. Añade las entradas a P16 y P17 y el corazón de
/// favorita; ver el detalle sigue sin significar haber usado la prenda.
class GarmentDetailScreen extends StatefulWidget {
  const GarmentDetailScreen({
    super.key,
    required this.garment,
    this.garmentService,
    this.uid = '',
    this.onCombinar,
  });

  final Garment garment;

  /// Servicio y UID de sesión necesarios para favorita/baja. Si no se inyectan
  /// (tests de solo lectura), la ficha conserva el corazón estático original.
  final GarmentService? garmentService;
  final String uid;

  /// RF-317: abre P18 con esta prenda como ancla. Inyectable en pruebas; por
  /// defecto reutiliza la ruta existente, sin pantalla intermedia.
  final VoidCallback? onCombinar;

  @override
  State<GarmentDetailScreen> createState() => _GarmentDetailScreenState();
}

class _GarmentDetailScreenState extends State<GarmentDetailScreen> {
  late Garment _garment;

  @override
  void initState() {
    super.initState();
    _garment = widget.garment;
  }

  void _close() => Navigator.of(context).pop<bool>(true);

  /// RF-317/318: el botón siempre está disponible. Si la prenda no está
  /// activa y disponible, el asistente muestra el aviso; nunca se cambia su
  /// estado ni se genera un outfit que la omita.
  void _combinar() {
    final accion = widget.onCombinar;
    if (accion != null) {
      accion();
      return;
    }
    Navigator.of(context).pushNamed(OutfitRoutes.generar, arguments: _garment);
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.edit, arguments: _garment);
    if (changed == true && mounted) {
      _close();
    }
  }

  Future<void> _deactivate() async {
    final service = widget.garmentService;
    if (service == null) {
      return;
    }
    final confirmed = await DeactivateConfirmationDialog.show(
      context,
      garmentService: service,
      uid: widget.uid,
      garment: _garment,
    );
    if (confirmed == true && mounted) {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      appBar: StyleMateAppBar(
        title: 'Ficha de la prenda',
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Semantics(
            button: true,
            label: 'Volver al armario',
            excludeSemantics: true,
            child: IconButton(
              key: const ValueKey<String>('volver-detalle-prenda'),
              tooltip: 'Volver al armario',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              icon: const Icon(
                flutter.Icons.arrow_back,
                color: StyleMateTheme.primary,
              ),
              onPressed: _close,
            ),
          ),
        ),
      ),
      maxWidth: 412,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const StyleMateHeader(
            kicker: 'Tu guardarropa',
            title: 'Detalle de la prenda',
            subtitle: 'Solo tú puedes ver estos datos.',
            centerTitle: false,
          ),
          _buildPhoto(),
          const SizedBox(height: 16),
          AuthCard(
            key: const ValueKey<String>('garment-detail-metadata'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _row('Nombre o etiqueta', _garment.nombreEtiqueta),
                _row(
                  'Categoría',
                  _catalogLabel(
                    _garment.categoria,
                    GarmentFormState.categoriaEtiquetas,
                  ),
                  key: 'categoria',
                ),
                _row(
                  _garment.patron != null ? 'Estampado' : 'Subcategoría',
                  SubcategoriaCatalog.etiqueta(_garment.subcategoria).isEmpty
                      ? _garment.subcategoria
                      : SubcategoriaCatalog.etiqueta(_garment.subcategoria),
                  key: 'subcategoria',
                ),
                _row(
                  'Estilo',
                  _garment.estilosIds.isEmpty
                      ? _catalogLabel(
                          _garment.estilo,
                          ProfilePreferenceCatalog.estiloLabels,
                        )
                      : _garment.estilosIds
                            .map(
                              (id) =>
                                  ProfilePreferenceCatalog.estiloLabels[id] ??
                                  id,
                            )
                            .join(', '),
                  key: 'estilo',
                ),
                _row('Clima apto', _garment.clima),
                _row('Ocasiones', _list(_garment.ocasiones)),
                _colorRow(),
                _row('Marca', _garment.marca),
                _disponibilidadRow(),
                _favoriteRow(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Ver el detalle no significa haber usado la prenda.',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
          const SizedBox(height: 16),
          StyleMateButton(
            key: const ValueKey<String>('garment-combinar'),
            label: '¿Con qué puedo combinar esta prenda?',
            onPressed: _combinar,
          ),
          const SizedBox(height: 6),
          const Text(
            'Será tu prenda principal en todas las propuestas. Solo se continúa si está disponible.',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            key: const ValueKey<String>('garment-edit'),
            label: 'Editar prenda',
            onPressed: _edit,
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            key: const ValueKey<String>('garment-deactivate'),
            label: 'Dar de baja',
            onPressed: _deactivate,
          ),
          const SizedBox(height: 10),
          StyleMateButton(label: 'Volver al armario', onPressed: _close),
        ],
      ),
    );
  }

  Widget _buildPhoto() {
    return Semantics(
      container: true,
      label: 'Foto privada de la prenda',
      child: AuthCard(
        child: SizedBox(
          height: 260,
          child: StyleMatePhoto(
            imageUrl: _garment.photoUrl,
            semanticLabel: 'Foto propia de ${_garment.nombreEtiqueta}',
            cacheWidth: 768,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  static String _list(List<String> values) =>
      values.isEmpty ? 'Sin dato' : values.join(', ');

  /// Muestra la etiqueta legible del catálogo; conserva el texto libre de
  /// filas anteriores cuando el valor no pertenece a ningún catálogo.
  static String? _catalogLabel(String? value, Map<String, String> labels) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return labels[value] ?? value;
  }

  Widget _row(String label, String? value, {String? key}) {
    final text = value == null || value.trim().isEmpty ? 'Sin dato' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: key == null
          ? _rowContent(label, text)
          : KeyedSubtree(
              key: ValueKey<String>('garment-detail-$key'),
              child: _rowContent(label, text),
            ),
    );
  }

  Widget _rowContent(String label, String text) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.muted,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.contrast,
        ),
      ),
    ],
  );

  /// RF-217: fila de disponibilidad. Sin servicio inyectado (tests de solo
  /// lectura) se conserva como dato de solo lectura, igual que el corazón.
  Widget _disponibilidadRow() {
    final service = widget.garmentService;
    if (service == null) {
      return _row(
        'Disponibilidad',
        Disponibilidad.etiqueta(_garment.disponibilidad),
        key: 'disponibilidad',
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: KeyedSubtree(
        key: const ValueKey<String>('garment-detail-disponibilidad'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Disponibilidad',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.muted,
              ),
            ),
            const SizedBox(height: 6),
            DisponibilidadSelector(
              garmentService: service,
              uid: widget.uid,
              garment: _garment,
              onUpdated: (updated) {
                if (mounted) {
                  setState(() => _garment = updated);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// RF-212: el corazón permanece en la fila «Favorita». Sin servicio inyectado
  /// se conserva la fila de solo lectura de las pruebas originales.
  Widget _favoriteRow() {
    final service = widget.garmentService;
    if (service == null) {
      return _row('Favorita', _garment.esFavorita ? 'Sí' : 'No');
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: KeyedSubtree(
        key: const ValueKey<String>('garment-detail-favorite'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Favorita',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.muted,
              ),
            ),
            const SizedBox(height: 6),
            FavoriteButton(
              garmentService: service,
              uid: widget.uid,
              garment: _garment,
              showLabel: true,
              onUpdated: (updated) {
                if (mounted) {
                  setState(() => _garment = updated);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorRow() {
    final id = _garment.colorDominante;
    final exact = _garment.color;
    // El nombre exacto escrito por la usuaria prevalece; el ID/slug solo es
    // respaldo de filas antiguas o de la paleta cerrada.
    final String label;
    if (exact != null && exact.trim().isNotEmpty) {
      label = exact;
    } else if (id == null || id.isEmpty) {
      label = 'Sin dato';
    } else {
      label = ProfilePreferenceCatalog.colorLabels[id] ?? id;
    }
    final swatch = id == null
        ? null
        : ProfilePreferenceCatalog.colorSwatches[id];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: KeyedSubtree(
        key: const ValueKey<String>('garment-detail-color'),
        child: Row(
          children: [
            if (swatch != null)
              Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: swatch,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: StyleMateTheme.line),
                ),
              ),
            Expanded(child: _rowContent('Color dominante', label)),
          ],
        ),
      ),
    );
  }
}
