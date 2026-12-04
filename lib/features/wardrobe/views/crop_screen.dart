import 'dart:typed_data';

// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icon, Icons;
import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/wardrobe/data/background_removal.dart';
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_crop.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// TASK-041: recorte en un Isolate. Se envían solo tipos primitivos y los
/// bytes (no instancias de `PhotoCompressor`, que no son serializables), con
/// una única pasada `copyCrop → bakeOrientation → compresión` por confirmación.
Future<Uint8List> _cropInBackground(List<Object> args) {
  final bytes = args[0] as Uint8List;
  final rect = CropRect(
    args[1] as double,
    args[2] as double,
    args[3] as double,
    args[4] as double,
  );
  return applyCrop(bytes, rect, extension: args[5] as String);
}

/// P14B — Editor de encuadre de la foto propia (RF-218).
///
/// Muestra la imagen con un rectángulo ajustable desde sus cuatro esquinas.
/// Los bytes originales no se tocan hasta «Usar foto»: «Cancelar» vuelve al
/// selector sin cambios y «Reiniciar encuadre» recupera el rect inicial. Al
/// usar la foto se aplica `copyCrop` → `bakeOrientation` → compresión existente
/// y los bytes resultantes alimentan la subida y la detección de color del
/// registro.
/// TASK-041/TASK-042: «Restablecer» devuelve los bytes sin recortar y es una
/// acción distinta de «Cancelar» (que no devuelve imagen) y de «Reiniciar
/// encuadre» (que nunca toca los bytes originales). Cada una conserva su clave
/// y su callback, y ahora también una etiqueta visible distinta.
class CropScreen extends StatefulWidget {
  const CropScreen({
    super.key,
    required this.bytes,
    required this.extension,
    required this.onConfirm,
    this.onCancel,
    this.onRestoreOriginal,
    this.compressor,
    this.useIsolate = true,
    this.backgroundRemoval = const LocalBackgroundRemoval(),
  });

  final Uint8List bytes;
  final String extension;
  final ValueChanged<Uint8List> onConfirm;
  final VoidCallback? onCancel;

  /// TASK-041: si se declara, recibe los bytes originales sin aplicar recorte.
  /// Si no, «Restablecer» usa `onConfirm` con los bytes intactos.
  final ValueChanged<Uint8List>? onRestoreOriginal;
  final PhotoCompressor? compressor;

  /// TASK-044: eliminación de fondo real y opcional. Puerto inyectable para
  /// pruebas; por defecto se usa la implementación local y gratuita.
  final BackgroundRemovalPort backgroundRemoval;

  /// TASK-041: en producción el recorte va al Isolate. En `testWidgets` se
  /// desactiva porque el zone fake-async no puede esperar mensajes reales de
  /// `Isolate`; el contrato del recorte se prueba en el mismo hilo.
  final bool useIsolate;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  late final double _aspect;
  CropRect _rect = CropRect.initial;
  bool _busy = false;
  bool _removiendoFondo = false;
  bool _fondoAplicado = false;
  Uint8List? _recorteParaComparar;
  BackgroundRemovalResult? _sinFondo;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Una sola decodificación ligera para fijar la proporción del editor; el
    // trabajo pesado del recorte sí va al Isolate en `_confirm`.
    var aspect = 1.0;
    try {
      final decoded = img.decodeImage(widget.bytes);
      if (decoded != null && decoded.height > 0) {
        aspect = decoded.width / decoded.height;
      }
    } catch (_) {
      // Una imagen no decodificable se informa al confirmar; aquí solo se
      // conserva una proporción segura para dibujar el editor.
    }
    _aspect = aspect > 0 ? aspect : 1.0;
  }

  /// TASK-041: devuelve la imagen intacta; no aplica recorte, no comprime y no
  /// equivale a «Cancelar». También se ofrece desde la previsualización.
  void _restoreOriginal() {
    if (_busy) {
      return;
    }
    _limpiarFondo();
    final original = Uint8List.fromList(widget.bytes);
    final callback = widget.onRestoreOriginal;
    if (callback != null) {
      callback(original);
    } else {
      widget.onConfirm(original);
    }
  }

  void _reset() {
    if (_busy) {
      return;
    }
    _limpiarFondo();
    setState(() {
      _rect = CropRect.initial;
      _error = null;
    });
  }

  void _limpiarFondo() {
    _sinFondo = null;
    _recorteParaComparar = null;
    _fondoAplicado = false;
  }

  /// TASK-044: primera pasada idéntica a «Usar foto» y, sobre esos bytes ya
  /// recortados, segmentación local del fondo. Nunca se sustituye la foto por
  /// un fondo blanco: si la segmentación falla o no es fiable se conserva el
  /// recorte y se informa, sin bloquear el flujo.
  Future<void> _quitarFondo() async {
    if (_busy || _removiendoFondo) {
      return;
    }
    setState(() {
      _removiendoFondo = true;
      _error = null;
    });
    try {
      final recorte = widget.useIsolate
          ? await compute(_cropInBackground, <Object>[
              widget.bytes,
              _rect.x,
              _rect.y,
              _rect.width,
              _rect.height,
              widget.extension,
            ])
          : await applyCrop(
              widget.bytes,
              _rect,
              extension: widget.extension,
              compressor: widget.compressor,
            );
      final resultado = await widget.backgroundRemoval.remove(recorte);
      if (!mounted) {
        return;
      }
      if (resultado == null || !resultado.esConfiable) {
        setState(() {
          _removiendoFondo = false;
          _error =
              'No pudimos separar el fondo de forma fiable. Tu recorte se '
              'conserva igual.';
        });
        return;
      }
      setState(() {
        _removiendoFondo = false;
        _recorteParaComparar = recorte;
        _sinFondo = resultado;
        _fondoAplicado = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _removiendoFondo = false;
          _error = 'No pudimos quitar el fondo. Tu recorte se conserva igual.';
        });
      }
    }
  }

  void _aceptarRecorte() {
    if (_busy || _removiendoFondo) {
      return;
    }
    setState(() => _fondoAplicado = false);
  }

  void _aceptarSinFondo() {
    if (_busy || _removiendoFondo) {
      return;
    }
    setState(() => _fondoAplicado = true);
  }

  void _cancel() {
    if (_busy) {
      return;
    }
    final callback = widget.onCancel;
    if (callback != null) {
      callback();
    } else {
      Navigator.of(context).pop<Uint8List>();
    }
  }

  void _drag(CropHandle handle, DragUpdateDetails details, BoxConstraints box) {
    if (_busy || box.maxWidth <= 0 || box.maxHeight <= 0) {
      return;
    }
    final dx = details.delta.dx / box.maxWidth;
    final dy = details.delta.dy / box.maxHeight;
    setState(() => _rect = _rect.resize(handle, dx, dy));
  }

  Future<void> _confirm() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // TASK-041: sin un compresor inyectado (caso real) el trabajo pesado va
      // a un Isolate; con compresor inyectado se respeta el contrato de pruebas.
      final cropped = widget.compressor == null && widget.useIsolate
          ? await compute<List<Object>, Uint8List>(_cropInBackground, <Object>[
              widget.bytes,
              _rect.x,
              _rect.y,
              _rect.width,
              _rect.height,
              widget.extension,
            ], debugLabel: 'stylemate-recorte')
          : await applyCrop(
              widget.bytes,
              _rect,
              extension: widget.extension,
              compressor: widget.compressor,
            );
      if (mounted) {
        final sinFondo = _sinFondo;
        final usarSinFondo = _fondoAplicado && sinFondo != null;
        widget.onConfirm(usarSinFondo ? sinFondo.bytes : cropped);
      }
    } on PhotoCropException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = WardrobeMessages.compressionError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      appBar: AppBar(
        backgroundColor: StyleMateTheme.complementary,
        iconTheme: const IconThemeData(color: StyleMateTheme.primary),
        title: const Text(
          'Recortar foto',
          style: TextStyle(
            color: StyleMateTheme.contrast,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        // TASK-032: MISMA flecha de retroceso que el resto de M1–M3; la acción
        // sigue siendo cancelar el recorte, ahora con etiqueta coherente.
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Semantics(
            button: true,
            label: 'Volver al detalle de la prenda',
            excludeSemantics: true,
            child: IconButton(
              key: const ValueKey<String>('crop-cancel-appbar'),
              tooltip: 'Volver al detalle de la prenda',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              icon: const flutter.Icon(
                flutter.Icons.arrow_back,
                color: StyleMateTheme.primary,
              ),
              onPressed: _busy ? null : _cancel,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          // TASK-046: ancho máximo; a 320 dp no desborda.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildEditor(),
                  const SizedBox(height: 12),
                  Semantics(
                    label: 'Encuadre seleccionado',
                    child: Text(
                      'Encuadre: ${(_rect.width * 100).round()}% × '
                      '${(_rect.height * 100).round()}%',
                      key: const ValueKey<String>('crop-rect-label'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildFondoOpcional(),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: const ValueKey<String>('crop-error'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: StyleMateTheme.secondary,
                          borderRadius: BorderRadius.circular(14),
                          border: const Border(
                            left: BorderSide(
                              color: StyleMateTheme.primary,
                              width: 4,
                            ),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: StyleMateTheme.contrast,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  StyleMateButton(
                    key: const ValueKey<String>('crop-confirm'),
                    label: 'Usar foto',
                    onPressed: _confirm,
                    isLoading: _busy,
                    enabled: !_busy,
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    hint: 'Volver a tu foto original sin recortar',
                    child: OutlinedButton.icon(
                      key: const ValueKey<String>('crop-restore-original'),
                      onPressed: _busy ? null : _restoreOriginal,
                      icon: const flutter.Icon(flutter.Icons.restore),
                      label: const Text('Restablecer'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    hint: 'Reiniciar encuadre: volver al recorte inicial',
                    child: OutlinedButton(
                      key: const ValueKey<String>('crop-reset'),
                      onPressed: _busy ? null : _reset,
                      child: const Text('Reiniciar encuadre'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    key: const ValueKey<String>('crop-cancel'),
                    onPressed: _busy ? null : _cancel,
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

  /// TASK-044: comparación original/resultado antes de aceptar. La opción es
  /// siempre opcional y reversible; el resultado es PNG con transparencia real.
  Widget _buildFondoOpcional() {
    final sinFondo = _sinFondo;
    return Semantics(
      container: true,
      label: 'Eliminación de fondo opcional',
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Quitar el fondo (opcional)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Se hace en tu teléfono, sin servicios de pago. Si no funciona, '
              'se conserva el recorte.',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const ValueKey<String>('crop-remove-background'),
                onPressed: (_busy || _removiendoFondo) ? null : _quitarFondo,
                icon: const flutter.Icon(
                  flutter.Icons.auto_fix_high_outlined,
                  size: 18,
                ),
                label: Text(
                  _removiendoFondo
                      ? 'Separando el fondo…'
                      : 'Quitar fondo de la foto',
                ),
              ),
            ),
            if (sinFondo != null && _recorteParaComparar != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            _recorteParaComparar!,
                            height: 88,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Recorte original',
                          style: TextStyle(
                            fontSize: 11,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          height: 88,
                          decoration: BoxDecoration(
                            color: StyleMateTheme.secondary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              sinFondo.bytes,
                              height: 88,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Sin fondo',
                          style: TextStyle(
                            fontSize: 11,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: const ValueKey<String>('crop-use-background-result'),
                      onPressed: _fondoAplicado ? null : _aceptarSinFondo,
                      child: const Text('Usar sin fondo'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: const ValueKey<String>('crop-keep-crop'),
                      onPressed: _fondoAplicado ? _aceptarRecorte : null,
                      child: const Text('Volver al recorte'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEditor() {
    return AuthCard(
      child: Semantics(
        label: 'Editor de encuadre de la foto',
        child: AspectRatio(
          aspectRatio: _aspect,
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      widget.bytes,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.fill,
                      errorBuilder: (_, _, _) => Container(
                        color: StyleMateTheme.secondary,
                        child: const flutter.Icon(flutter.Icons.image_outlined),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _CropOverlayPainter(_rect)),
                ),
                _handle(CropHandle.nw, box, flutter.Icons.crop_free),
                _handle(CropHandle.ne, box, flutter.Icons.crop_free),
                _handle(CropHandle.sw, box, flutter.Icons.crop_free),
                _handle(CropHandle.se, box, flutter.Icons.crop_free),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _handle(CropHandle handle, BoxConstraints box, IconData icon) {
    final left = switch (handle) {
      CropHandle.nw || CropHandle.sw => _rect.x,
      CropHandle.ne || CropHandle.se => _rect.right,
    };
    final top = switch (handle) {
      CropHandle.nw || CropHandle.ne => _rect.y,
      CropHandle.sw || CropHandle.se => _rect.bottom,
    };
    // TASK-046: caja táctil de 48×48 centrada en la esquina (offset −24) y
    // clampada para que ningún tirador quede cortado a 320 dp.
    final dx = left * box.maxWidth;
    final dy = top * box.maxHeight;
    final esquina = switch (handle) {
      CropHandle.nw => 'superior izquierda',
      CropHandle.ne => 'superior derecha',
      CropHandle.sw => 'inferior izquierda',
      CropHandle.se => 'inferior derecha',
    };
    return Positioned(
      left: dx - (dx >= 24 ? 24 : dx),
      top: dy - (dy >= 24 ? 24 : dy),
      child: Semantics(
        button: true,
        label: 'Ajustar esquina $esquina',
        child: GestureDetector(
          key: ValueKey<String>('crop-handle-${handle.name}'),
          behavior: HitTestBehavior.opaque,
          // En pantallas dentro de un scroll, el recognizer horizontal gana
          // la arena frente al desplazamiento vertical; el pan sigue activo
          // para gestos mixtos en dispositivo real.
          onHorizontalDragUpdate: (details) => _drag(handle, details, box),
          onPanUpdate: (details) => _drag(handle, details, box),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: StyleMateTheme.primary,
                  shape: BoxShape.circle,
                ),
                child: flutter.Icon(
                  icon,
                  size: 18,
                  color: StyleMateTheme.complementary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pinta el área atenuada fuera del rectángulo y su borde morado institucional.
class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter(this.rect);

  final CropRect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = StyleMateTheme.contrast.withValues(alpha: 0.6);
    final left = rect.x * size.width;
    final top = rect.y * size.height;
    final right = rect.right * size.width;
    final bottom = rect.bottom * size.height;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, top), dim);
    canvas.drawRect(
      Rect.fromLTWH(0, bottom, size.width, size.height - bottom),
      dim,
    );
    canvas.drawRect(Rect.fromLTWH(0, top, left, bottom - top), dim);
    canvas.drawRect(
      Rect.fromLTWH(right, top, size.width - right, bottom - top),
      dim,
    );

    final border = Paint()
      ..color = StyleMateTheme.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(
      Rect.fromLTWH(left, top, right - left, bottom - top),
      border,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.rect != rect;
}
