import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';
import 'package:stylemate/features/wardrobe/views/camera_screen.dart';

class _FakePreview implements CameraPreviewAdapter {
  bool _ready = false;
  int initCalls = 0;
  int releaseCalls = 0;

  @override
  bool get isReady => _ready;

  @override
  Future<void> initialize() async {
    initCalls++;
    _ready = true;
  }

  @override
  Widget buildPreview(BuildContext context) => const SizedBox(
    key: ValueKey<String>('fake-camera-preview'),
    width: double.infinity,
    height: 260,
  );

  @override
  Future<void> release() async {
    releaseCalls++;
    _ready = false;
  }
}

class _FakePicker implements PhotoPickerPort {
  _FakePicker({this.permission = PhotoPermission.granted, this.result});

  PhotoPermission permission;
  PhotoPickResult? result;
  int takeCalls = 0;

  @override
  Future<PhotoPermission> requestCameraPermission() async => permission;

  @override
  Future<PhotoPermission> requestGalleryPermission() async => permission;

  @override
  Future<PhotoPickResult> takePhoto() async {
    takeCalls++;
    return result ?? const PhotoPickResult(PhotoPickStatus.cancelled);
  }

  @override
  Future<PhotoPickResult> pickFromGallery() async => takePhoto();

  @override
  Future<void> openSettings() async {}
}

class _FakeService extends GarmentService {
  int calls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async {
    calls++;
    return PreparedPhoto(
      localPath: localPath,
      storagePath: '$uid/x.$extension',
      signedUrl: 'https://firmado',
    );
  }
}

class _Host extends StatefulWidget {
  const _Host({required this.viewModel, required this.preview});

  final CaptureViewModel viewModel;
  final CameraPreviewAdapter preview;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  PreparedPhoto? resultado;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          key: const ValueKey<String>('open-camera'),
          onPressed: () async {
            resultado = await Navigator.of(context).push<PreparedPhoto>(
              MaterialPageRoute<PreparedPhoto>(
                builder: (_) => CameraScreen(
                  viewModel: widget.viewModel,
                  previewAdapterFactory: () => widget.preview,
                ),
              ),
            );
            if (mounted) {
              setState(() {});
            }
          },
          child: const Text('Abrir cámara'),
        ),
        Text(
          resultado == null ? 'sin-foto' : 'con-foto',
          key: const ValueKey<String>('resultado'),
        ),
      ],
    ),
  );
}

Future<void> _abrir(
  WidgetTester tester, {
  PhotoPickResult? result,
  PhotoPermission permission = PhotoPermission.granted,
  CameraPreviewAdapter? preview,
  GarmentService? service,
}) async {
  final picker = _FakePicker(permission: permission, result: result);
  final adapter = preview ?? _FakePreview();
  final viewModel = CaptureViewModel(
    picker: picker,
    garmentService: service ?? _FakeService(),
    uid: 'uid-1',
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: _Host(viewModel: viewModel, preview: adapter),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('open-camera')));
  await tester.pumpAndSettle();
}

PhotoPickResult _foto(Uint8List bytes) => PhotoPickResult(
  PhotoPickStatus.picked,
  // Ruta vacía: en `testWidgets` el zone es fake-async y una escritura real
  // `dart:io` nunca completaría. El flujo de bytes se prueba igual.
  localPath: '',
  extension: 'jpg',
  bytes: bytes,
);

void main() {
  testWidgets('con permiso hay vista previa real y el recuadro captura', (
    tester,
  ) async {
    final preview = _FakePreview();
    final picker = _FakePicker(result: _foto(Uint8List.fromList([1, 2, 3])));
    final viewModel = CaptureViewModel(
      picker: picker,
      garmentService: _FakeService(),
      uid: 'uid-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: _Host(viewModel: viewModel, preview: preview),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('open-camera')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('fake-camera-preview')),
      findsOneWidget,
    );
    expect(preview.initCalls, 1);

    await tester.tap(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
    );
    await tester.pumpAndSettle();

    expect(picker.takeCalls, 1);
    expect(preview.releaseCalls, greaterThanOrEqualTo(1));
    expect(viewModel.status, CaptureState.reviewing);
    expect(find.text('Usar esta foto'), findsOneWidget);
  });

  testWidgets('la previsualización ofrece las cinco acciones', (tester) async {
    await _abrir(tester, result: _foto(Uint8List.fromList([4, 5, 6])));
    await tester.tap(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Usar esta foto'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('crop-open')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('capture-restore-original')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('capture-retake')),
      findsOneWidget,
    );
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('recuperar original devuelve los bytes al formulario', (
    tester,
  ) async {
    final original = Uint8List.fromList(const <int>[7, 8, 9]);
    final service = _FakeService();
    final picker = _FakePicker(result: _foto(original));
    final viewModel = CaptureViewModel(
      picker: picker,
      garmentService: service,
      uid: 'uid-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: _Host(viewModel: viewModel, preview: _FakePreview()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('open-camera')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
    );
    await tester.pumpAndSettle();

    await viewModel.applyCroppedBytes(Uint8List.fromList(const <int>[0]));
    await tester.pumpAndSettle();
    expect(viewModel.preview!.bytes, isNot(original));

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('capture-restore-original')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('capture-restore-original')),
    );
    await tester.pumpAndSettle();
    expect(viewModel.preview!.bytes, original);

    await tester.ensureVisible(find.text('Usar esta foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar esta foto'));
    // `uploading` muestra un indicador animado: no se puede `pumpAndSettle`.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(service.calls, 1);
    expect(find.byKey(const ValueKey<String>('resultado')), findsOneWidget);
  });

  testWidgets('permiso denegado muestra galería y ajustes sin cerrar', (
    tester,
  ) async {
    await _abrir(tester, permission: PhotoPermission.permanentlyDenied);
    expect(find.text('Elegir de la galería'), findsOneWidget);
    expect(find.text('Abrir Ajustes'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
      findsNothing,
    );
  });

  testWidgets('error de captura permite reintentar', (tester) async {
    await _abrir(
      tester,
      result: const PhotoPickResult(
        PhotoPickStatus.error,
        message: 'No se pudo leer la foto',
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('capture-preview-frame')),
    );
    await tester.pumpAndSettle();
    expect(find.text('No se pudo leer la foto'), findsOneWidget);
    expect(find.text('Intentar de nuevo'), findsOneWidget);
  });
}
