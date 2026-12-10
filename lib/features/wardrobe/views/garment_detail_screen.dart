// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_app_bar.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P15 — Ficha de una prenda propia (RF-207/208/209 + RF-210/211/212).
///
/// TASK-125: metadatos mínimos (categoría, estampado si existe, color y
/// favorita). «Generar» abre el asistente con esta prenda como ancla y «Editar»
/// entra solo a cambiar la foto. Disponibilidad y baja siguen en el menú de la
/// tarjeta del armario, sin cambios.

class GarmentDetailScreen extends StatefulWidget {
  const GarmentDetailScreen({
    super.key,
    required this.garment,
    this.garmentService,
    this.uid = '',
    this.onCombinar,
  });

  final Garment garment;

  /// Servicio y UID de sesión necesarios para el corazón de favorita. Si no se
  /// inyectan (tests de solo lectura), se conserva la fila estática original.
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

  /// RF-317/318: el botón siempre está disponible. Abre el asistente con esta
  /// prenda como ancla; si la prenda no está activa y disponible, el asistente
  /// muestra el aviso. Nunca se cambia su estado ni se genera un outfit que la
  /// omita.
  Future<void> _combinar() async {
    final accion = widget.onCombinar;
    if (accion != null) {
      accion();
      return;
    }
    final service = widget.garmentService;
    if (service == null) {
      // Ficha de solo lectura (pruebas): se conserva la ruta P18 existente.
      Navigator.of(context)
          .pushNamed(OutfitRoutes.generar, arguments: _garment);
      return;
    }
    final armario = WardrobeViewModel(garmentService: service, uid: widget.uid);
    try {
      await armario.load();
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => AssistantChatSheet(wardrobe: armario, ancla: _garment),
      );
    } finally {
      armario.dispose();
    }
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.edit, arguments: _garment);
    if (changed == true && mounted) {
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
          Text(
            _tipoPrenda(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 12),
          _buildPhoto(),
          const SizedBox(height: 20),
          AuthCard(
            key: const ValueKey<String>('garment-detail-metadata'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _row('Categoría', _categoriaEtiqueta(), key: 'categoria'),
                if (_garment.patron != null)
                  _row('Estampado', _estampadoEtiqueta(), key: 'estampado'),
                _colorRow(),
                _favoriteRow(),
              ],
            ),
          ),
          const SizedBox(height: 40),
          Row(
            children: <Widget>[
              Expanded(
                child: StyleMateButton(
                  key: const ValueKey<String>('garment-combinar'),
                  label: 'Generar',
                  hideLabel: true,
                  icon: flutter.Icons.auto_awesome,
                  backgroundColor: StyleMateColors.oldMoneyCream,
                  foregroundColor: StyleMateColors.oldMoneyGold,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  semanticLabel: 'Generar outfit con esta prenda como ancla',
                  tooltip: 'Generar',
                  onPressed: _combinar,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StyleMateButton(
                  key: const ValueKey<String>('garment-edit'),
                  label: 'Editar',
                  hideLabel: true,
                  icon: flutter.Icons.edit_outlined,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  semanticLabel: 'Editar prenda',
                  tooltip: 'Editar',
                  onPressed: _edit,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StyleMateButton(
                  key: const ValueKey<String>('garment-volver'),
                  label: 'Armario',
                  hideLabel: true,
                  icon: flutter.Icons.checkroom,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  semanticLabel: 'Volver al armario',
                  tooltip: 'Volver al armario',
                  onPressed: _close,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tipo de prenda legible (p. ej. «Pantalón») centrado sobre la foto.
  String _tipoPrenda() {
    final categoria = _catalogLabel(
      _garment.categoria,
      GarmentFormState.categoriaEtiquetas,
    );
    return categoria?.isNotEmpty ?? false ? categoria! : 'Prenda';
  }

  /// Etiqueta legible de la categoría para la fila de metadatos.
  String _categoriaEtiqueta() =>
      _catalogLabel(_garment.categoria, GarmentFormState.categoriaEtiquetas) ??
      (_garment.categoria.trim().isEmpty ? 'Sin dato' : _garment.categoria);

  /// Estampado solo cuando la prenda lo tiene; nunca se inventa.
  String _estampadoEtiqueta() {
    final patron = _garment.patron;
    if (patron == null || patron.trim().isEmpty) {
      return 'Sin dato';
    }
    final etiqueta = SubcategoriaCatalog.etiqueta(patron);
    return etiqueta.isEmpty ? patron : etiqueta;
  }

  Widget _buildPhoto() {
    return Semantics(
      container: true,
      label: 'Foto privada de la prenda',
      child: Center(
        child: SizedBox(
          width: 200,
          height: 170,
          child: StyleMatePhoto(
            imageUrl: _garment.photoUrl,
            semanticLabel: 'Foto privada de la prenda',
            fit: BoxFit.contain,
            cacheWidth: 512,
            borderRadius: StyleMateTheme.radiusXL16,
            backgroundColor: Colors.white,
          ),
        ),
      ),
    );
  }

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

  Widget _rowContent(String label, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$label: ',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: StyleMateTheme.contrast,
        ),
      ),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: StyleMateTheme.muted,
          ),
        ),
      ),
    ],
  );

  /// RF-212: «Favorita:» + corazón solo. El estado se entiende por el relleno
  /// del corazón (blanco = no favorita), sin texto adicional.
  Widget _favoriteRow() {
    final service = widget.garmentService;
    const etiqueta = Text(
      'Favorita: ',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: StyleMateTheme.contrast,
      ),
    );
    if (service == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            etiqueta,
            Icon(
              _garment.esFavorita
                  ? flutter.Icons.favorite
                  : flutter.Icons.favorite_border,
              size: 24,
              color: _garment.esFavorita
                  ? StyleMateTheme.accent
                  : StyleMateTheme.contrast,
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: KeyedSubtree(
        key: const ValueKey<String>('garment-detail-favorite'),
        child: Row(
          children: [
            etiqueta,
            FavoriteButton(
              garmentService: service,
              uid: widget.uid,
              garment: _garment,
              showLabel: false,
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
    // El nombre visible nunca incluye el código HEX; si el dato antiguo lo
    // traía, se descarta aquí y solo se usa para calcular la muestra.
    final nombre = nombreColorVisible(exact);
    // El nombre exacto escrito por la usuaria prevalece; el ID/slug solo es
    // respaldo de filas antiguas o de la paleta cerrada.
    final String label;
    if (nombre.isNotEmpty) {
      label = nombre;
    } else if (id != null && id.isNotEmpty) {
      label = ProfilePreferenceCatalog.colorLabels[id] ?? id;
    } else if ((exact ?? '').trim().isNotEmpty) {
      label = 'Color personalizado';
    } else {
      label = 'Sin dato';
    }
    final hayColor = nombre.isNotEmpty || (id != null && id.isNotEmpty);
    final swatch = hayColor ? muestraColorPrenda(exact, id) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: KeyedSubtree(
        key: const ValueKey<String>('garment-detail-color'),
        child: Row(
          children: [
            if (swatch != null)
              Container(
                width: 18,
                height: 18,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                  border: Border.all(color: StyleMateTheme.line),
                ),
              ),
            Expanded(child: _rowContent('Color', label)),
          ],
        ),
      ),
    );
  }
}
