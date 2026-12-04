import 'dart:typed_data';

// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// `flutter.Icons` evita el glifo incorrecto de `material_ui` (TASK-009).
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_form_data.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';

/// Alta/edición de un producto de maquillaje propio.
///
/// El color se elige visualmente o se resuelve por un nombre conocido. No hay
/// reconocimiento facial, cámara de selfie, visión por foto ni inferencia de
/// categoría. La foto del producto sigue siendo privada y separada del color.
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
  late final TextEditingController _acabado;
  late final TextEditingController _tono;
  final List<_TonoMaquillaje> _tonos = <_TonoMaquillaje>[];
  late String _categoria;
  late bool _disponible;
  String _colorHex = '';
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
    _acabado = TextEditingController(text: producto?.acabado ?? '');
    _tono = TextEditingController();
    _colorHex = producto?.colorHex ?? '';
    // Si no hubo hex explícito, un nombre conocido conserva su muestra.
    if (_colorHex.isEmpty) {
      _colorHex = hexMaquillajeConocido(_color.text) ?? '';
    }
    for (final tono in producto?.tonos ?? const <String>[]) {
      _tonos.add(_TonoMaquillaje.fromCampo(tono, _tonos.length + 1));
    }
    _categoria = MakeupProduct.categorias.contains(producto?.categoria)
        ? producto!.categoria
        : MakeupProduct.categorias.first;
    _disponible = producto?.estaDisponible ?? true;
  }

  @override
  void dispose() {
    _nombre.dispose();
    _color.dispose();
    _acabado.dispose();
    _tono.dispose();
    super.dispose();
  }

  Future<void> _tomarFoto() => _seleccionar(widget.picker.takePhoto());

  Future<void> _desdeGaleria() => _seleccionar(widget.picker.pickFromGallery());

  Future<void> _seleccionar(Future<PhotoPickResult> futuro) async {
    PhotoPickResult resultado;
    try {
      resultado = await futuro;
    } catch (_) {
      if (mounted) {
        setState(() => _mensaje = 'No pudimos abrir la cámara.');
      }
      return;
    }
    if (!mounted) return;
    switch (resultado.status) {
      case PhotoPickStatus.picked:
        setState(() {
          _bytes = resultado.bytes;
          _extension = resultado.extension ?? 'jpg';
          _mensaje = null;
        });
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
    if (original == null || !mounted) return;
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
    if (recortado != null && mounted) setState(() => _bytes = recortado);
  }

  void _nombreColorCambiado(String valor) {
    setState(() {
      _colorHex = hexMaquillajeConocido(valor) ?? '';
      _mensaje = null;
    });
  }

  Future<void> _elegirColorPrincipal() async {
    final seleccion = await _abrirSelectorColor(
      nombreInicial: _color.text,
      colorInicial: _colorHex,
      titulo: _categoria == 'sombras'
          ? 'Color del producto'
          : 'Color del maquillaje',
    );
    if (seleccion == null || !mounted) return;
    setState(() {
      _color.text = seleccion.nombre;
      _colorHex = seleccion.colorHex;
      _mensaje = null;
    });
  }

  Future<void> _agregarTono() async {
    final valor = _tono.text.trim();
    if (_tonos.length >= MakeupProduct.maxTonos) {
      setState(
        () => _mensaje =
            'Como máximo puedes guardar ${MakeupProduct.maxTonos} tonos.',
      );
      return;
    }
    final conocido = hexMaquillajeConocido(valor);
    if (conocido != null) {
      setState(() {
        _tonos.add(
          _TonoMaquillaje(
            original: null,
            nombre: valor,
            colorHex: conocido,
            originalNombre: valor,
            originalColorHex: conocido,
          ),
        );
        _tono.clear();
        _mensaje = null;
      });
      return;
    }
    // Un nombre no resoluble no inventa una muestra: se abre selección visual.
    await _editarTono(null, nombreInicial: valor);
  }

  Future<void> _agregarTonoVisual() =>
      _editarTono(null, nombreInicial: _tono.text.trim());

  Future<void> _editarTono(int? indice, {String? nombreInicial}) async {
    final actual = indice == null ? null : _tonos[indice];
    final seleccion = await _abrirSelectorColor(
      nombreInicial: nombreInicial ?? actual?.nombre ?? '',
      colorInicial: actual?.colorHex ?? '',
      titulo: indice == null ? 'Añadir tono' : 'Editar tono ${indice + 1}',
    );
    if (seleccion == null || !mounted) return;
    setState(() {
      final tono = _TonoMaquillaje(
        original: actual?.original,
        nombre: seleccion.nombre,
        colorHex: seleccion.colorHex,
        originalNombre: seleccion.nombre,
        originalColorHex: seleccion.colorHex,
      );
      if (indice == null) {
        if (_tonos.length >= MakeupProduct.maxTonos) {
          _mensaje =
              'Como máximo puedes guardar ${MakeupProduct.maxTonos} tonos.';
          return;
        }
        _tonos.add(tono);
      } else {
        _tonos[indice] = tono;
      }
      _tono.clear();
      _mensaje = null;
    });
  }

  Future<_ColorSeleccionado?> _abrirSelectorColor({
    required String nombreInicial,
    required String colorInicial,
    required String titulo,
  }) {
    var hsv = HSVColor.fromColor(
      _colorDesdeHex(colorInicial) ??
          _colorDesdeHex(hexMaquillajeConocido(nombreInicial)) ??
          const Color(0xFFFFFFFF),
    );
    final nombreController = TextEditingController(text: nombreInicial.trim());

    final dialogo = showDialog<_ColorSeleccionado>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: StyleMateTheme.complementary,
          title: Text(
            titulo,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
            ),
          ),
          content: SizedBox(
            width: 390,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Muestra seleccionada',
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: hsv.toColor(),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: StyleMateTheme.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (nombreVisible, hex) in _muestrasRapidas)
                        Semantics(
                          button: true,
                          label: 'Elegir $nombreVisible',
                          child: InkWell(
                            onTap: () => setDialogState(() {
                              hsv = HSVColor.fromColor(_colorDesdeHex(hex)!);
                              nombreController.text = nombreVisible;
                            }),
                            borderRadius: BorderRadius.circular(8),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              child: Center(
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: _colorDesdeHex(hex),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: StyleMateTheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey<String>('color-tono-nombre'),
                    controller: nombreController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del color',
                      hintText: 'Ej. Rosa, negro, tono cálido',
                    ),
                  ),
                  const SizedBox(height: 4),
                  _controlColor(
                    etiqueta: 'Tono',
                    valor: hsv.hue,
                    maximo: 360,
                    onChanged: (valor) =>
                        setDialogState(() => hsv = hsv.withHue(valor)),
                  ),
                  _controlColor(
                    etiqueta: 'Saturación',
                    valor: hsv.saturation,
                    maximo: 1,
                    onChanged: (valor) =>
                        setDialogState(() => hsv = hsv.withSaturation(valor)),
                  ),
                  _controlColor(
                    etiqueta: 'Brillo',
                    valor: hsv.value,
                    maximo: 1,
                    onChanged: (valor) =>
                        setDialogState(() => hsv = hsv.withValue(valor)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            SizedBox(
              height: 48,
              child: TextButton(
                autofocus: true,
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancelar'),
              ),
            ),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const ValueKey<String>('color-tono-confirmar'),
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateTheme.primary,
                  foregroundColor: StyleMateTheme.contrast,
                ),
                onPressed: () {
                  final nombreFinal = nombreController.text.trim().isEmpty
                      ? 'Tono personalizado'
                      : nombreController.text.trim();
                  Navigator.of(dialogContext).pop<_ColorSeleccionado>(
                    _ColorSeleccionado(
                      nombre: nombreFinal,
                      // El usuario puede conservar un nombre conocido o modificar
                      // la muestra; la selección visual siempre prevalece aquí.
                      colorHex: _hexDesdeColor(hsv.toColor()),
                    ),
                  );
                },
                child: const Text('Confirmar'),
              ),
            ),
          ],
        ),
      ),
    );
    return dialogo.whenComplete(nombreController.dispose);
  }

  Widget _controlColor({
    required String etiqueta,
    required double valor,
    required double maximo,
    required ValueChanged<double> onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Semantics(
      label: etiqueta,
      child: Slider(
        value: valor.clamp(0, maximo).toDouble(),
        min: 0,
        max: maximo,
        onChanged: onChanged,
      ),
    ),
  );

  Future<void> _guardar() async {
    if (_guardando || widget.viewModel.guardando) return;
    // Recomputar evita una muestra obsoleta si el nombre cambió en el mismo turno.
    final colorHexEfectivo =
        hexEfectivoMaquillaje(nombre: _color.text, colorHex: _colorHex) ?? '';
    final datos = MakeupFormData(
      nombre: _nombre.text,
      categoria: _categoria,
      color: _color.text,
      colorHex: colorHexEfectivo,
      acabado: _acabado.text,
      disponibilidad: _disponible
          ? MakeupProduct.disponible
          : MakeupProduct.noDisponible,
      tonos: List<String>.unmodifiable(_tonos.map((tono) => tono.aCampo())),
    );
    final validacion = datos.validar();
    if (validacion != null) {
      setState(() => _mensaje = validacion);
      return;
    }
    if (widget.esNuevo && _bytes == null) {
      setState(
        () => _mensaje = 'Añade una foto del producto antes de guardar.',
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
    if (!mounted) return;
    if (guardado != null) {
      Navigator.of(context).pop<bool>(true);
      return;
    }
    setState(() {
      _guardando = false;
      _mensaje = widget.viewModel.mensajeError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final esPaletaSombras = _categoria == 'sombras';
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      appBar: AppBar(
        backgroundColor: StyleMateTheme.complementary,
        iconTheme: const IconThemeData(color: StyleMateTheme.primary),
        title: Text(
          widget.esNuevo ? 'Añadir maquillaje' : 'Editar maquillaje',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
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
                    subtitle: 'Solo tú ves esta foto y estos datos.',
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
                          'Categoría',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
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
                                onSelected: (_) => setState(() {
                                  _categoria = categoria;
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          esPaletaSombras
                              ? 'Color del producto (opcional)'
                              : 'Color del maquillaje (opcional)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: StyleMateTheme.contrast,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          label: 'Nombre del color',
                          child: TextField(
                            key: const ValueKey<String>('makeup-color'),
                            controller: _color,
                            onChanged: _nombreColorCambiado,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del color',
                              hintText: 'Ej. rojo, rosa, negro o tono cálido',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (_colorHex.isNotEmpty)
                              _MuestraColor(
                                colorHex: _colorHex,
                                etiqueta: 'Color seleccionado',
                              ),
                            SizedBox(
                              height: 48,
                              child: TextButton.icon(
                                key: const ValueKey<String>(
                                  'makeup-color-abrir',
                                ),
                                onPressed: _elegirColorPrincipal,
                                icon: const Icon(
                                  flutter.Icons.palette_outlined,
                                ),
                                label: const Text('Abrir paleta'),
                              ),
                            ),
                          ],
                        ),
                        if (_color.text.trim().isNotEmpty && _colorHex.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'No encontramos ese color. Elige una muestra.',
                              style: TextStyle(
                                fontSize: 12,
                                color: StyleMateTheme.contrast,
                                height: 1.3,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        const Text(
                          'Blanco, negro, rosa, rojo, naranja, morado y beige '
                          'generan su muestra automáticamente. No es necesario '
                          'escribir código hexadecimal.',
                          style: TextStyle(
                            fontSize: 11,
                            color: StyleMateTheme.muted,
                            height: 1.3,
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
                        Text(
                          esPaletaSombras ? 'Paleta de sombras' : 'Tonos',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: StyleMateTheme.contrast,
                          ),
                        ),
                        if (esPaletaSombras)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'No se exige color principal único. Añade cero, '
                              'uno o varios tonos.',
                              style: TextStyle(
                                fontSize: 12,
                                color: StyleMateTheme.muted,
                                height: 1.3,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Semantics(
                          label: 'Nombre de un tono',
                          child: TextField(
                            key: const ValueKey<String>('makeup-tono'),
                            controller: _tono,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del tono',
                              hintText: 'Ej. rosa o tono cálido',
                            ),
                            onSubmitted: (_) => _agregarTono(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SizedBox(
                              height: 48,
                              child: TextButton.icon(
                                key: const ValueKey<String>(
                                  'makeup-tono-anadir',
                                ),
                                icon: const Icon(flutter.Icons.add),
                                label: const Text('+ Añadir tono'),
                                onPressed:
                                    _tonos.length >= MakeupProduct.maxTonos
                                    ? null
                                    : _agregarTono,
                              ),
                            ),
                            SizedBox(
                              height: 48,
                              child: TextButton.icon(
                                key: const ValueKey<String>(
                                  'makeup-tono-anadir-visual',
                                ),
                                icon: const Icon(
                                  flutter.Icons.palette_outlined,
                                ),
                                label: const Text('Elegir muestra'),
                                onPressed:
                                    _tonos.length >= MakeupProduct.maxTonos
                                    ? null
                                    : _agregarTonoVisual,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_tonos.length}/${MakeupProduct.maxTonos} tonos',
                          style: const TextStyle(
                            fontSize: 12,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                        if (_tonos.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Sin tonos.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < _tonos.length; i++) _filaTono(i),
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

  Widget _filaTono(int indice) {
    final tono = _tonos[indice];
    return Padding(
      key: ValueKey<String>('makeup-tono-fila-$indice'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        label:
            '${tono.nombre}, ${tono.colorHex == null ? 'sin muestra' : 'muestra disponible'}',
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (tono.colorHex != null)
              _MuestraColor(colorHex: tono.colorHex!, etiqueta: tono.nombre)
            else
              const SizedBox(
                width: 32,
                height: 32,
                child: Center(
                  child: Icon(flutter.Icons.help_outline, size: 20),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 80, maxWidth: 180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tono.nombre.isEmpty ? 'Tono ${indice + 1}' : tono.nombre,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                      height: 1.3,
                    ),
                  ),
                  if (tono.colorHex == null)
                    const Text(
                      'Revisar tono',
                      style: TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: TextButton.icon(
                key: ValueKey<String>('makeup-tono-editar-$indice'),
                onPressed: () => _editarTono(indice),
                icon: const Icon(flutter.Icons.edit_outlined, size: 16),
                label: const Text('Editar tono'),
              ),
            ),
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                key: ValueKey<String>('makeup-tono-eliminar-$indice'),
                tooltip: 'Eliminar tono ${indice + 1}',
                onPressed: () => setState(() => _tonos.removeAt(indice)),
                icon: const Icon(flutter.Icons.delete_outline, size: 20),
                color: StyleMateTheme.primary,
              ),
            ),
          ],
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
                        errorBuilder: (_, _, _) => const Text(
                          'No se pudo cargar la foto. Conserva el recorte anterior.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : (producto?.fotoUrl != null
                          ? StyleMatePhoto(
                              imageUrl: producto!.fotoUrl,
                              semanticLabel:
                                  'Foto privada del producto ${producto.nombre}',
                              cacheWidth: 512,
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
              label: const Text('Elegir de la galería'),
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

  String _etiqueta(String categoria) => MakeupProduct(
    id: '',
    nombre: categoria,
    categoria: categoria,
  ).categoriaEtiqueta;
}

class _MuestraColor extends StatelessWidget {
  const _MuestraColor({required this.colorHex, required this.etiqueta});

  final String colorHex;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Semantics(
    label: etiqueta,
    child: Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: _colorDesdeHex(colorHex) ?? StyleMateTheme.secondary,
        shape: BoxShape.circle,
        border: Border.all(color: StyleMateTheme.primary),
      ),
    ),
  );
}

class _ColorSeleccionado {
  const _ColorSeleccionado({required this.nombre, required this.colorHex});

  final String nombre;
  final String colorHex;
}

class _TonoMaquillaje {
  const _TonoMaquillaje({
    required this.original,
    required this.nombre,
    required this.colorHex,
    required this.originalNombre,
    required this.originalColorHex,
  });

  factory _TonoMaquillaje.fromCampo(String campo, int posicion) {
    final original = campo;
    var resto = campo.trim();
    String? explicito;
    final coincidencia = RegExp(r'(?:^|[\s|;:,])(#[0-9A-Fa-f]{6})\s*$')
        .firstMatch(resto);
    if (coincidencia != null) {
      explicito = coincidencia.group(1)!.toUpperCase();
      resto = resto.substring(0, coincidencia.start).trim();
      resto = resto.replaceAll(RegExp(r'[\s|;:,]+$'), '').trim();
    }
    final nombre = resto.isEmpty ? 'Tono $posicion' : resto;
    final colorHex = explicito ?? hexMaquillajeConocido(nombre);
    return _TonoMaquillaje(
      original: original,
      nombre: nombre,
      colorHex: colorHex,
      originalNombre: nombre,
      originalColorHex: colorHex,
    );
  }

  final String? original;
  final String nombre;
  final String? colorHex;
  final String originalNombre;
  final String? originalColorHex;

  bool get _sinCambios =>
      original != null &&
      nombre == originalNombre &&
      colorHex == originalColorHex;

  String aCampo() {
    if (_sinCambios) return original!;
    if (colorHex == null) return nombre.trim();
    return '${nombre.trim()} ${colorHex!.toUpperCase()}';
  }
}

Color? _colorDesdeHex(String? valor) {
  final texto = valor?.trim() ?? '';
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(texto)) return null;
  return Color(0xFF000000 | int.parse(texto.substring(1), radix: 16));
}

String _hexDesdeColor(Color color) {
  final rgb = color.toARGB32() & 0x00FFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

const List<(String, String)> _muestrasRapidas = <(String, String)>[
  ('blanco', '#FFFFFF'),
  ('negro', '#000000'),
  ('rosa', '#FFC0CB'),
  ('rojo', '#FF0000'),
  ('naranja', '#FFA500'),
  ('morado', '#800080'),
  ('beige', '#F5F5DC'),
];
