import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart' as camera;
import 'package:flutter/material.dart' as flutter show Icon, IconData, Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// TASK-041: aísla el plugin de cámara del widget. Permite probar la
/// interactividad del recuadro sin abrir el hardware ni llamar al canal nativo.
abstract class CameraPreviewAdapter {
  bool get isReady;

  Future<void> initialize();

  Widget buildPreview(BuildContext context);

  Future<void> release();
}

/// Adaptador real (RF-202): una sola cámara, sin audio y con inicialización
/// diferida hasta que el permiso fue concedido (`CaptureState.ready`).
class DeviceCameraPreviewAdapter implements CameraPreviewAdapter {
  camera.CameraController? _controller;

  @override
  bool get isReady => _controller?.value.isInitialized ?? false;

  @override
  Future<void> initialize() async {
    if (isReady) {
      return;
    }
    final cameras = await camera.availableCameras();
    if (cameras.isEmpty) {
      throw camera.CameraException('sinCamara', 'No hay cámara disponible');
    }
    final controller = camera.CameraController(
      cameras.first,
      camera.ResolutionPreset.medium,
      enableAudio: false,
    );
    _controller = controller;
    try {
      await controller.initialize();
    } catch (_) {
      await controller.dispose();
      _controller = null;
      rethrow;
    }
  }

  @override
  Widget buildPreview(BuildContext context) =>
      camera.CameraPreview(_controller!);

  @override
  Future<void> release() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      await controller.dispose();
    }
  }
}

/// P12 — Cámara (RF-202, CP-08): permiso solo al abrir, vista previa real
/// dentro del recuadro, captura → previsualizar → usar/recortar/repetir/
/// recuperar original/cancelar. Denegar o cancelar no cierra la app.
class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    required this.viewModel,
    this.previewAdapterFactory,
  });

  final CaptureViewModel viewModel;

  /// Inyectable en pruebas; por defecto se usa el adaptador del plugin real.
  final CameraPreviewAdapter Function()? previewAdapterFactory;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late final CameraPreviewAdapter _preview;
  bool _initializing = false;
  String? _previewError;

  @override
  void initState() {
    super.initState();
    _preview =
        widget.previewAdapterFactory?.call() ?? DeviceCameraPreviewAdapter();
    widget.viewModel.addListener(_onChanged);
    unawaited(widget.viewModel.start());
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    if (widget.viewModel.status == CaptureState.ready) {
      unawaited(_ensurePreview());
    } else {
      unawaited(_releasePreview());
    }
    setState(() {});
  }

  /// Crea el visor una sola vez por sesión de cámara; un fallo se muestra como
  /// estado de error local sin cerrar la pantalla ni perder el permiso.
  Future<void> _ensurePreview() async {
    if (_initializing || _preview.isReady || _previewError != null) {
      return;
    }
    _initializing = true;
    try {
      await _preview.initialize();
      if (mounted) {
        setState(() => _previewError = null);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _previewError = WardrobeMessages.unsupportedImage);
      }
    } finally {
      _initializing = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _releasePreview() async {
    await _preview.release();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    unawaited(_releasePreview());
    super.dispose();
  }

  /// TASK-041: antes de abrir `image_picker` se libera el `CameraController`
  /// para que no haya dos clientes de cámara peleando el mismo hardware.
  Future<void> _capture() async {
    await _releasePreview();
    await widget.viewModel.capture();
    if (mounted && widget.viewModel.status == CaptureState.ready) {
      await _ensurePreview();
    }
  }

  Future<void> _returnPhoto() async {
    final photo = await widget.viewModel.confirm();
    if (photo != null && mounted) {
      Navigator.of(context).pop<PreparedPhoto>(photo);
    }
  }

  Future<void> _restoreOriginal() async {
    await widget.viewModel.restoreOriginal();
  }

  /// RF-218: abre el editor de encuadre. Siempre parte de los bytes originales
  /// cacheados (si existen) para que recortes sucesivos no se acumulen.
  /// «Cancelar» no devuelve bytes; «Restablecer» devuelve la imagen
  /// intacta; «Confirmar» devuelve los bytes recortados.
  Future<void> _openCrop() async {
    final preview = widget.viewModel.preview;
    final source = widget.viewModel.originalBytes ?? preview?.bytes;
    if (source == null || !mounted) {
      return;
    }
    final result = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(
        builder: (_) => CropScreen(
          bytes: source,
          extension: preview?.extension ?? 'jpg',
          onConfirm: (bytes) => Navigator.of(context).pop<Uint8List>(bytes),
          onRestoreOriginal: (bytes) =>
              Navigator.of(context).pop<Uint8List>(bytes),
          onCancel: () => Navigator.of(context).pop<Uint8List>(),
        ),
      ),
    );
    if (result != null && mounted) {
      await widget.viewModel.applyCroppedBytes(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      appBar: null,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StyleMateHeader(
            kicker: 'Nueva prenda',
            title: 'Cámara',
            subtitle: 'Solo pedimos acceso cuando decides abrirla.',
          ),
          const SizedBox(height: 20),
          _buildContent(),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (widget.viewModel.status) {
      case CaptureState.requesting:
      case CaptureState.capturing:
      case CaptureState.uploading:
        return Semantics(
          label: widget.viewModel.status == CaptureState.uploading
              ? 'Preparando foto'
              : 'Cargando la cámara',
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 56),
            child: Center(
              child: SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: StyleMateTheme.primary,
                ),
              ),
            ),
          ),
        );
      case CaptureState.denied:
        return _buildDenied();
      case CaptureState.error:
        return _buildError();
      case CaptureState.ready:
        return _buildReady();
      case CaptureState.reviewing:
        return _buildReview();
    }
  }

  Widget _buildDenied() {
    return StyleMateCard(
      semanticLabel: 'Acceso a la cámara denegado',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            flutter.Icons.no_photography,
            size: 40,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              widget.viewModel.message ?? WardrobeMessages.cameraDenied,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: StyleMateTheme.contrast,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Elegir de la galería',
            onPressed: () =>
                Navigator.of(context).pushReplacementNamed(WardrobeRoutes.gallery),
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            label: 'Abrir Ajustes',
            variant: StyleMateButtonType.secondary,
            onPressed: () => widget.viewModel.openSettings(),
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            label: 'Cancelar',
            variant: StyleMateButtonType.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return StyleMateCard(
      semanticLabel: 'Error al usar la cámara',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            flutter.Icons.error_outline,
            size: 40,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              widget.viewModel.message ?? WardrobeMessages.unsupportedImage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: StyleMateTheme.contrast,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Intentar de nuevo',
            onPressed: _capture,
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            label: 'Cancelar',
            variant: StyleMateButtonType.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildReady() {
    final previewReady = _preview.isReady && _previewError == null;
    return StyleMateCard(
      semanticLabel: 'Vista previa de la cámara',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: 'Abrir la cámara para encuadrar la prenda',
            child: GestureDetector(
              key: const ValueKey<String>('capture-preview-frame'),
              behavior: HitTestBehavior.opaque,
              onTap: _capture,
              child: Container(
                height: 260,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: StyleMateTheme.secondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: StyleMateTheme.line, width: 2),
                ),
                child: previewReady
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          _preview.buildPreview(context),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 10,
                            child: Center(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: StyleMateTheme.secondary
                                      .withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(12),
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Toca para capturar',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: StyleMateTheme.contrast,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : _placeholder(
                        previewReady ? flutter.Icons.photo_camera : Icons.error_outline,
                        _previewError ?? 'Encuadra tu prenda y captura',
                      ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          StyleMateButton(
            label: 'Capturar foto',
            onPressed: _capture,
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            label: 'Cancelar',
            variant: StyleMateButtonType.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(flutter.IconData icon, String text) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 56, color: StyleMateTheme.primary),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: StyleMateTheme.muted),
        ),
      ],
    );
  }

  Widget _buildReview() {
    final preview = widget.viewModel.preview;
    if (preview == null) {
      return _buildReady();
    }
    final busy = widget.viewModel.status == CaptureState.uploading;
    return StyleMateCard(
      semanticLabel: 'Vista previa de la foto capturada',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Vista previa de la foto capturada',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                preview.bytes ?? widget.viewModel.originalBytes ?? Uint8List(0),
                height: 260,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 260,
                  color: StyleMateTheme.secondary,
                  child: const Icon(Icons.image_outlined),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Usar esta foto — La foto vuelve al formulario de la prenda. '
            'Guardar la prenda es un paso aparte.',
            style: TextStyle(
              fontSize: 13,
              color: StyleMateTheme.muted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          StyleMateButton(
            label: 'Usar esta foto',
            onPressed: _returnPhoto,
            isLoading: busy,
            enabled: !busy,
          ),
          if (preview.bytes != null ||
              widget.viewModel.originalBytes != null) ...[
            const SizedBox(height: 10),
            StyleMateButton(
              key: const ValueKey<String>('crop-open'),
              label: 'Recortar foto',
              variant: StyleMateButtonType.secondary,
              icon: flutter.Icons.crop,
              onPressed: busy ? null : _openCrop,
            ),
            const SizedBox(height: 10),
            Semantics(
              hint: 'Devuelve la foto original sin recortar',
              child: StyleMateButton(
                key: const ValueKey<String>('capture-restore-original'),
                label: 'Restablecer',
                variant: StyleMateButtonType.secondary,
                icon: flutter.Icons.restore,
                onPressed: widget.viewModel.canRestoreOriginal
                    ? _restoreOriginal
                    : null,
              ),
            ),
          ],
          const SizedBox(height: 10),
          StyleMateButton(
            key: const ValueKey<String>('capture-retake'),
            label: 'Repetir',
            variant: StyleMateButtonType.secondary,
            icon: flutter.Icons.refresh,
            onPressed: busy ? null : widget.viewModel.retake,
          ),
          const SizedBox(height: 10),
          StyleMateButton(
            label: 'Cancelar',
            variant: StyleMateButtonType.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
