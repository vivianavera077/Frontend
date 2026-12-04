import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
// `flutter.Icons` evita el glifo incorrecto de `material_ui` (TASK-009).
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_form_data.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';

/// Alta/ediciÃ³n de un producto de maquillaje propio (AMM-02).
///
/// Reutiliza el picker existente (permisos, validaciÃ³n y compresiÃ³n) y el
/// editor de encuadre de M2. No hay reconocimiento facial, cÃ¡mara de selfie ni
/// inferencia automÃ¡tica de categorÃ­a o color: todo lo elige la persona.
class MakeupProductFormScreen extends StatefulWidget {
  const MakeupProductFormScreen({
    super.key,
    required this.viewModel,
    required this.photoStore,
    required this.picker,
    required this.producto,
  });

  final MakeupInventoryViewModel viewModel;
  final MakeupPhotoStore photoStore;
  final PhotoPickerPort picker;
  final MakeupProduct? producto;

  bool get esNuevo => producto == null;

  @override
  State<MakeupProductFormScreen> createState() =>
      _MakeupProductFormScreenState();
}

class _MakeupProductFormScreenState extends State<MakeupProductFormScreen> {
  late final TextEditingController _nombre;
  late final TextEditingController _color;
  late final TextEditingController _hex;
  late final TextEditingController _acabado;
  late final TextEditingController _tono;
  final List<String> _tonos = <String>[];
  late String _categoria;
  late bool _disponible;
  Uint8List? _bytes;
  String? _extension;
  String? _mensaje;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final producto = widget.producto;
    _nombre = TextEditingController(text: producto?.nombre ?? '');
    _color = TextEditingController(text: producto?.color ?? '');
    _hex = TextEditingController(text: producto?.colorHex ?? '');
    _acabado = TextEditingController(text: producto?.acabado ?? '');
    _tono = TextEditingController();
    _tonos.addAll(producto?.tonos ?? const <String>[]);
    _categoria = MakeupProduct.categorias.contains(producto?.categoria)
        ? producto!.categoria
        : MakeupProduct.categorias.first;
    _disponible = producto?.estaDisponible ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _color.dispose();
    _hex.dispose();
    _acabado.dispose();
    _tono.dispose();
    super.dispose();
  }

  Future<void> _tomarFoto() async {
    await _seleccionar(widget.picker.takePhoto());
  }

  Future<void> _desdeGaleria() async {
    await _seleccionar(widget.picker.pickFromGallery());
  }

  Future<void> _seleccionar(Future<PhotoPickResult> futuro) async {
    PhotoPickResult resultado;
    try {
      resultado = await futuro;
    } catch (_) {
      if (mounted) {
        setState(() => _mensaje = 'No pudimos abrir la cÃ¡mara.');
      }
      return;
    }
    if (!mounted) {
      return;
    }
    switch (resultado.status) {
      case PhotoPickStatus.picked:
        setState(() {
          _bytes = resultado.bytes;
          _extension = resultado.extension ?? 'jpg';
          _mensaje = null;
        });
        break;
      case PhotoPickStatus.cancelled:
        break;
      default:
        setState(
          () => _mensaje = resultado.message ?? 'No pudimos usar esa foto.',
        );
    }
  }

  Future<void> _recortar() async {
    final original = _bytes;
    if (original == null || !mounted) {
      return;
    }
    final recortado = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        builder: (_) => CropScreen(
          bytes: original,
          extension: _extension ?? 'jpg',
          onConfirm: (bytes) => Navigator.of(context).pop<Uint8List>(bytes),
          onRestoreOriginal: (bytes) =>
              Navigator.of(context).pop<Uint8List>(bytes),
          onCancel: () => Navigator.of(context).pop<Uint8List>(),
        ),
      ),
    );
    if (recortado != null && mounted) {
      setState(() => _bytes = recortado);
    }
  }

  void _agregarTono() {
    final valor = _tono.text.trim();
    if (valor.isEmpty) {
      return;
    }
    if (_tonos.length >= MakeupProduct.maxTonos) {
      setState(
        () => _mensaje =
            'Como mÃ¡ximo puedes guardar ${MakeupProduct.maxTonos} tonos.',
      );
      return;
    }
    setState(() {
      _tonos.add(valor);
      _tono.clear();
      _mensaje = null;
    });
  }

  Future<void> _guardar() async {
    if (_guardando || widget.viewModel.guardando) {
      return;
    }
    final datos = MakeupFormData(
      nombre: _nombre.text,
      categoria: _categoria,
      color: _color.text,
      colorHex: _hex.text,
      acabado: _acabado.text,
      disponibilidad: _disponible
          ? MakeupProduct.disponible
          : MakeupProduct.noDisponible,
      tonos: List<String>.unmodifiable(_tonos),
    );
    final validacion = datos.validar();
    if (validacion != null) {
      setState(() => _mensaje = validacion);
      return;
    }
    if (widget.esNuevo && _bytes == null) {
      setState(
        () => _mensaje = 'AÃ±ade una foto del producto antes de guardar.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _mensaje = null;
    });
    final guardado = await widget.viewModel.guardar(
      datos: datos,
      esNuevo: widget.esNuevo,
      existente: widget.producto,
      bytes: _bytes,
      extension: _extension,
    );
    if (!mounted) {
      return;
    }
    if (guardado != null) {
      Navigator.of(context).pop<bool>(true);
      return;
    }
    setState(() {
      _guardando = false;
      // El mensaje de la ViewModel explica la causa sin exponer detalles.
      _mensaje = widget.viewModel.mensajeError;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      appBar: AppBar(
        backgroundColor: StyleMateTheme.complementary,
        iconTheme: const IconThemeData(color: StyleMateTheme.primary),
        title: Text(
          widget.esNuevo ? 'AÃ±adir maquillaje' : 'Editar maquillaje',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: StyleMateTheme.contrast,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StyleMateHeader(
                    kicker: 'Mi maquillaje',
                    title: 'Producto propio',
                    subtitle: 'Solo tÃº ves esta foto y estos datos.',
                  ),
                  const SizedBox(height: 16),
                  _buildFoto(),
                  const SizedBox(height: 12),
                  AuthCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          label: 'Nombre del producto',
                          child: TextField(
                            key: const ValueKey<String>('makeup-nombre'),
                            controller: _nombre,
                            maxLength: MakeupProduct.limiteNombre,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del producto',
                              hintText: 'Ej. Labial rojo cereza',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'CategorÃ­a',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: StyleMateTheme.contrast,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final categoria in MakeupProduct.categorias)
                              StyleMateCatalogChip(
                                value: 'makeup-categoria-$categoria',
                                label: _etiqueta(categoria),
                                selected: _categoria == categoria,
                                onSelected: (_) =>
                                    setState(() => _categoria = categoria),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          label: 'Color elegido por ti',
                          child: TextField(
                            key: const ValueKey<String>('makeup-color'),
                            controller: _color,
                            decoration: const InputDecoration(
                              labelText: 'Color (nombre)',
                              hintText: 'Ej. Rojo cereza',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          label: 'Color en hexadecimal',
                          child: TextField(
                            key: const ValueKey<String>('makeup-hex'),
                            controller: _hex,
                            decoration: const InputDecoration(
                              labelText: 'Color hexadecimal',
                              hintText: '#RRGGBB',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          label: 'Acabado',
                          child: TextField(
                            key: const ValueKey<String>('makeup-acabado'),
                            controller: _acabado,
                            decoration: const InputDecoration(
                              labelText: 'Acabado (opcional)',
                              hintText: 'Ej. Mate, satinado',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AuthCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          label: 'Tonos de la paleta',
                          child: TextField(
                            key: const ValueKey<String>('makeup-tono'),
                            controller: _tono,
                            decoration: const InputDecoration(
                              labelText: 'Tono de paleta',
                              hintText: 'Ej. Rosado nude',
                            ),
                            onSubmitted: (_) => _agregarTono(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: TextButton.icon(
                            key: const ValueKey<String>('makeup-tono-anadir'),
                            icon: const Icon(
                              flutter.Icons.add,
                              color: StyleMateTheme.primary,
                            ),
                            label: const Text('AÃ±adir tono'),
                            onPressed: _agregarTono,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_tonos.length}/${MakeupProduct.maxTonos} tonos',
                          style: const TextStyle(
                            fontSize: 12,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _tonos.length; i++)
                              Chip(
                                key: ValueKey<String>('makeup-tono-$i'),
                                label: Text(_tonos[i]),
                                onDeleted: () =>
                                    setState(() => _tonos.removeAt(i)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AuthCard(
                    child: SizedBox(
                      height: 56,
                      child: Semantics(
                        label: 'Producto disponible',
                        child: Material(
                          color: Colors.transparent,
                          child: SwitchListTile(
                            key: const ValueKey<String>('makeup-disponible'),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Disponible para sugerencias',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: StyleMateTheme.contrast,
                              ),
                            ),
                            value: _disponible,
                            activeThumbColor: StyleMateTheme.primary,
                            onChanged: (valor) =>
                                setState(() => _disponible = valor),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_mensaje != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: AuthCard(
                        error: true,
                        child: Text(
                          _mensaje!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: StyleMateTheme.contrast,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  StyleMateButton(
                    key: const ValueKey<String>('makeup-guardar'),
                    label: widget.esNuevo
                        ? 'Guardar producto'
                        : 'Guardar cambios',
                    onPressed: _guardar,
                    isLoading: _guardando,
                    enabled: !_guardando,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _guardando
                        ? null
                        : () => Navigator.of(context).pop<bool>(false),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFoto() {
    final producto = widget.producto;
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Foto privada del producto',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 180,
                color: StyleMateTheme.secondary,
                alignment: Alignment.center,
                child: _bytes != null
                    ? Image.memory(
                        _bytes!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          flutter.Icons.image_outlined,
                          color: StyleMateTheme.primary,
                        ),
                      )
                    : (producto?.fotoUrl != null
                          ? CachedNetworkImage(
                              imageUrl: producto!.fotoUrl!,
                              fit: BoxFit.cover,
                              placeholder: (_, _) =>
                                  Container(color: StyleMateTheme.secondary),
                              errorWidget: (_, _, _) => const Icon(
                                flutter.Icons.image_not_supported_outlined,
                                color: StyleMateTheme.primary,
                              ),
                            )
                          : const Icon(
                              flutter.Icons.add_a_photo_outlined,
                              color: StyleMateTheme.primary,
                              size: 44,
                            )),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              key: const ValueKey<String>('makeup-camara'),
              icon: const Icon(
                flutter.Icons.photo_camera,
                color: StyleMateTheme.primary,
              ),
              label: const Text('Tomar una foto'),
              onPressed: _tomarFoto,
            ),
          ),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              key: const ValueKey<String>('makeup-galeria'),
              icon: const Icon(
                flutter.Icons.photo_library,
                color: StyleMateTheme.primary,
              ),
              label: const Text('Elegir de la galerÃ­a'),
              onPressed: _desdeGaleria,
            ),
          ),
          if (_bytes != null)
            SizedBox(
              height: 48,
              child: TextButton.icon(
                key: const ValueKey<String>('makeup-recortar'),
                icon: const Icon(
                  flutter.Icons.crop,
                  color: StyleMateTheme.primary,
                ),
                label: const Text('Recortar foto'),
                onPressed: _recortar,
              ),
            ),
        ],
      ),
    );
  }

  String _etiqueta(String categoria) {
    return MakeupProduct(
      id: '',
      nombre: categoria,
      categoria: categoria,
    ).categoriaEtiqueta;
  }
}
