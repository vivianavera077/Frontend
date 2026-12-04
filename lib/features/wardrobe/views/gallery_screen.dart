import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';

/// P13 — Galería (RF-203, CP-09): selector del sistema, previsualizar y
/// usar/recortar/elegir otra/recuperar original/cancelar. Todo el recuadro es
/// interactivo; un archivo no admitido explica el motivo y cómo corregirlo sin
/// cerrar la app.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.viewModel});

  final GalleryViewModel viewModel;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    unawaited(widget.viewModel.start());
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _returnPhoto() async {
    final photo = await widget.viewModel.confirm();
    if (photo != null && mounted) {
      Navigator.of(context).pop<PreparedPhoto>(photo);
    }
  }

  Future<void> _pick() => widget.viewModel.pick();

  Future<void> _restoreOriginal() => widget.viewModel.restoreOriginal();

  /// RF-218: editor de encuadre sobre los bytes originales cacheados (si los
  /// hay) para no acumular recortes. «Cancelar» no devuelve imagen;
  /// «Restablecer» devuelve la foto intacta y «Confirmar» la recortada.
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
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: Center(
          // TASK-046: ancho máximo; a 320 dp no desborda.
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
                    kicker: 'Nueva prenda',
                    title: 'Galería',
                    subtitle: 'Elige una foto JPG o PNG de tu armario.',
                  ),
                  const SizedBox(height: 20),
                  _buildContent(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (widget.viewModel.status) {
      case GalleryState.requesting:
      case GalleryState.uploading:
        return Semantics(
          label: widget.viewModel.status == GalleryState.uploading
              ? 'Preparando foto'
              : 'Cargando la galería',
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 56),
            child: Center(
              child: CircularProgressIndicator(color: StyleMateTheme.primary),
            ),
          ),
        );
      case GalleryState.denied:
        return _buildDenied();
      case GalleryState.unsupported:
      case GalleryState.error:
        return _buildProblem();
      case GalleryState.selecting:
        return _buildSelecting();
      case GalleryState.previewing:
        return _buildPreview();
    }
  }

  Widget _buildDenied() {
    return AuthCard(
      error: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.photo_library_outlined,
            size: 40,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              widget.viewModel.message ?? WardrobeMessages.galleryDenied,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: StyleMateTheme.contrast,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(label: 'Elegir foto', onPressed: _pick),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => widget.viewModel.openSettings(),
            child: const Text('Abrir Ajustes'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Widget _buildProblem() {
    return AuthCard(
      error: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.image_not_supported_outlined,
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
            label: 'Elegir otra foto',
            onPressed: () => widget.viewModel.chooseAnother(),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Widget _buildSelecting() {
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: 'Abrir el selector de fotos del sistema',
            child: GestureDetector(
              key: const ValueKey<String>('gallery-picker-frame'),
              behavior: HitTestBehavior.opaque,
              onTap: _pick,
              child: Container(
                height: 220,
                decoration: BoxDecoration(
                  color: StyleMateTheme.secondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: StyleMateTheme.line, width: 2),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.photo_library,
                          size: 52,
                          color: StyleMateTheme.primary,
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Selecciona una foto de tu galería',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Toca el recuadro para abrir el selector',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          StyleMateButton(label: 'Elegir foto', onPressed: _pick),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final preview = widget.viewModel.preview;
    if (preview == null) {
      return _buildSelecting();
    }
    final busy = widget.viewModel.status == GalleryState.uploading;
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Vista previa de la foto elegida',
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
            OutlinedButton.icon(
              key: const ValueKey<String>('crop-open'),
              onPressed: busy ? null : _openCrop,
              icon: const Icon(Icons.crop),
              label: const Text('Recortar foto'),
            ),
            const SizedBox(height: 10),
            Semantics(
              hint: 'Devuelve la foto original sin recortar',
              child: OutlinedButton.icon(
                key: const ValueKey<String>('gallery-restore-original'),
                onPressed: widget.viewModel.canRestoreOriginal
                    ? _restoreOriginal
                    : null,
                icon: const Icon(Icons.restore),
                label: const Text('Restablecer'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton(
            key: const ValueKey<String>('gallery-choose-another'),
            onPressed: busy ? null : () => widget.viewModel.chooseAnother(),
            child: const Text('Elegir otra'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}
