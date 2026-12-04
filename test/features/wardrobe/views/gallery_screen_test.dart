import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';
import 'package:stylemate/features/wardrobe/views/gallery_screen.dart';

class _FakePicker implements PhotoPickerPort {
  _FakePicker({this.permission = PhotoPermission.granted, this.result});

  PhotoPermission permission;
  PhotoPickResult? result;
  int pickCalls = 0;

  @override
  Future<PhotoPermission> requestCameraPermission() async => permission;

  @override
  Future<PhotoPermission> requestGalleryPermission() async => permission;

  @override
  Future<PhotoPickResult> takePhoto() async => pickFromGallery();

  @override
  Future<PhotoPickResult> pickFromGallery() async {
    pickCalls++;
    return result ?? const PhotoPickResult(PhotoPickStatus.cancelled);
  }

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
      storagePath: '$uid/y.$extension',
      signedUrl: 'https://firmado',
    );
  }
}

class _Host extends StatefulWidget {
  const _Host({required this.viewModel});

  final GalleryViewModel viewModel;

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
          key: const ValueKey<String>('open-gallery'),
          onPressed: () async {
            resultado = await Navigator.of(context).push<PreparedPhoto>(
              MaterialPageRoute<PreparedPhoto>(
                builder: (_) => GalleryScreen(viewModel: widget.viewModel),
              ),
            );
            if (mounted) {
              setState(() {});
            }
          },
          child: const Text('Abrir galería'),
        ),
        Text(
          resultado == null ? 'sin-foto' : 'con-foto',
          key: const ValueKey<String>('resultado'),
        ),
      ],
    ),
  );
}

Future<_FakePicker> _abrir(
  WidgetTester tester, {
  PhotoPickResult? result,
  PhotoPermission permission = PhotoPermission.granted,
  GalleryViewModel? viewModel,
}) async {
  final picker = _FakePicker(permission: permission, result: result);
  final vm =
      viewModel ??
      GalleryViewModel(
        picker: picker,
        garmentService: _FakeService(),
        uid: 'uid-1',
      );
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: _Host(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('open-gallery')));
  await tester.pumpAndSettle();
  return picker;
}

PhotoPickResult _foto(Uint8List bytes) => PhotoPickResult(
  PhotoPickStatus.picked,
  // Ruta vacía: `testWidgets` usa fake-async y una escritura `dart:io`
  // real nunca completaría; los bytes se prueban directamente.
  localPath: '',
  extension: 'jpg',
  bytes: bytes,
);

void main() {
  testWidgets('todo el recuadro abre el selector real y muestra la foto', (
    tester,
  ) async {
    final picker = await _abrir(
      tester,
      result: _foto(Uint8List.fromList([1, 2, 3])),
    );
    expect(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
      findsOneWidget,
    );
    expect(find.text('Elegir foto'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
    );
    await tester.pumpAndSettle();

    expect(picker.pickCalls, 1);
    expect(find.text('Usar esta foto'), findsOneWidget);
  });

  testWidgets('la previsualización ofrece las cinco acciones', (tester) async {
    await _abrir(tester, result: _foto(Uint8List.fromList([4, 5])));
    await tester.tap(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Usar esta foto'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('crop-open')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('gallery-restore-original')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('gallery-choose-another')),
      findsOneWidget,
    );
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('recuperar original devuelve los bytes al formulario', (
    tester,
  ) async {
    final original = Uint8List.fromList(const <int>[6, 7, 8]);
    final service = _FakeService();
    final vm = GalleryViewModel(
      picker: _FakePicker(result: _foto(original)),
      garmentService: service,
      uid: 'uid-1',
    );
    await _abrir(tester, viewModel: vm);
    await tester.tap(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
    );
    await tester.pumpAndSettle();

    await vm.applyCroppedBytes(Uint8List.fromList(const <int>[0]));
    await tester.pumpAndSettle();
    expect(vm.preview!.bytes, isNot(original));

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('gallery-restore-original')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('gallery-restore-original')),
    );
    await tester.pumpAndSettle();
    expect(vm.preview!.bytes, original);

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

  testWidgets('permiso denegado conserva la opción de reintentar', (
    tester,
  ) async {
    await _abrir(tester, permission: PhotoPermission.denied);
    expect(find.text('Abrir Ajustes'), findsOneWidget);
    expect(find.text('Elegir foto'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
      findsNothing,
    );
  });

  testWidgets('formato no admitido explica la causa sin cerrar', (
    tester,
  ) async {
    await _abrir(
      tester,
      result: const PhotoPickResult(
        PhotoPickStatus.unsupported,
        message: 'Formato no admitido',
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('gallery-picker-frame')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Formato no admitido'), findsOneWidget);
    expect(find.text('Elegir otra foto'), findsOneWidget);
  });
}
