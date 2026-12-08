// TASK-125-FE/TASK-123: recorte de fondo on-device con `native_cutout`.
//
// Vive bajo `views/` porque la tarjeta autoriza las pruebas de esa ruta y el
// recorte se aplica desde la pantalla de registro/edición. Cubre la interfaz
// inyectable y su integración con «Cambiar foto» sin tocar la red ni el
// dispositivo real.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:native_cutout/native_cutout.dart';
import 'package:native_cutout/native_cutout_platform_interface.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/background_removal.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/native_cutout_remover.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

/// Plataforma nativa simulada: permite comprobar la descarga del modelo de
/// ML Kit sin dispositivo ni red reales.
class _PlataformaFake extends NativeCutoutPlatform {
  _PlataformaFake({required this.disponible, this.descargaExitosa = true});

  bool disponible;
  final bool descargaExitosa;
  int descargas = 0;
  int recortes = 0;

  @override
  Future<bool> isModelAvailable() async => disponible;

  @override
  Future<bool> downloadModel() async {
    descargas++;
    if (descargaExitosa) {
      disponible = true;
    }
    return descargaExitosa;
  }

  @override
  Future<CutoutResult> removeBackground(
    String imagePath, {
    required CutoutOptions options,
  }) async {
    recortes++;
    return CutoutBytesSuccess(Uint8List.fromList(<int>[1, 2, 3]));
  }
}

class _RemoverFijo implements BackgroundRemover {
  _RemoverFijo(this.salida);

  final Uint8List? salida;
  int llamadas = 0;
  String? rutaRecibida;

  @override
  Future<Uint8List?> remove(String imagePath) async {
    llamadas++;
    rutaRecibida = imagePath;
    return salida;
  }
}

/// Respaldo local simulado: permite comprobar la cadena sin red ni dispositivo.
class _LocalFijo implements BackgroundRemovalPort {
  _LocalFijo(this.salida, {this.lanzar = false});

  final BackgroundRemovalResult? salida;
  final bool lanzar;
  int llamadas = 0;
  Uint8List? bytesRecibidos;

  @override
  Future<BackgroundRemovalResult?> remove(Uint8List bytes) async {
    llamadas++;
    bytesRecibidos = bytes;
    if (lanzar) {
      throw StateError('segmentación local fallida');
    }
    return salida;
  }
}

class _Picker implements PhotoPickerPort {
  _Picker(this.resultado);

  final PhotoPickResult resultado;

  @override
  Future<PhotoPermission> requestCameraPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPermission> requestGalleryPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPickResult> takePhoto() async => resultado;

  @override
  Future<PhotoPickResult> pickFromGallery() async => resultado;

  @override
  Future<void> openSettings() async {}
}

class _FotoService extends GarmentService {
  String? extensionRecibida;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async {
    extensionRecibida = extension;
    return PreparedPhoto(
      localPath: localPath,
      storagePath: '$uid/foto.$extension',
      signedUrl: 'https://firma.invalid/foto.$extension',
    );
  }
}

void main() {
  group('native_cutout on-device', () {
    late NativeCutoutPlatform original;

    setUp(() {
      original = NativeCutoutPlatform.instance;
    });

    tearDown(() {
      NativeCutoutPlatform.instance = original;
    });

    test('sin soporte de plataforma no lanza y conserva la foto', () async {
      // En pruebas no hay ML Kit: el remover devuelve null sin romper el flujo.
      final resultado = await const NativeCutoutRemover().remove('/tmp/x.jpg');
      expect(resultado, isNull);
    });

    test('si el modelo falta, lo descarga antes de recortar', () async {
      final plataforma = _PlataformaFake(disponible: false);
      NativeCutoutPlatform.instance = plataforma;

      final resultado = await const NativeCutoutRemover().remove('/tmp/x.jpg');

      expect(resultado, isNotNull);
      expect(plataforma.descargas, 1);
      expect(plataforma.recortes, 1);
    });

    test('con el modelo disponible no descarga', () async {
      final plataforma = _PlataformaFake(disponible: true);
      NativeCutoutPlatform.instance = plataforma;

      final resultado = await const NativeCutoutRemover().remove('/tmp/x.jpg');

      expect(resultado, isNotNull);
      expect(plataforma.descargas, 0);
      expect(plataforma.recortes, 1);
    });

    test('si la descarga falla no recorta y conserva la foto', () async {
      final plataforma = _PlataformaFake(
        disponible: false,
        descargaExitosa: false,
      );
      NativeCutoutPlatform.instance = plataforma;

      final resultado = await const NativeCutoutRemover().remove('/tmp/x.jpg');

      expect(resultado, isNull);
      expect(plataforma.descargas, 1);
      expect(plataforma.recortes, 0);
    });

    test('un recorte aceptado se guarda como PNG', () {
      final recorte = Uint8List.fromList(<int>[1, 2, 3]);
      expect(extensionTrasRecorte('jpg', recorte), 'png');
      expect(extensionTrasRecorte('jpg', null), 'jpg');
    });
  });

  testWidgets('«Cambiar foto» mantiene el flujo si el recorte no aplica', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final service = _FotoService();
    final remover = _RemoverFijo(null);
    final vm = RegisterViewModel.forEdit(
      garmentService: service,
      uid: 'uid-1',
      garment: Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'uid-1/g.jpg',
        'categoria': 'calzado',
        'created_at': '2026-11-21T10:00:00Z',
      }),
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: RegisterScreen(
          viewModel: vm,
          backgroundRemover: remover,
          backgroundRemoval: _LocalFijo(null),
          picker: _Picker(
            PhotoPickResult(
              PhotoPickStatus.picked,
              localPath: '/tmp/foto.jpg',
              extension: 'jpg',
              bytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('edit-change-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cámara'));
    await tester.pumpAndSettle();

    expect(remover.llamadas, 1);
    expect(remover.rutaRecibida, '/tmp/foto.jpg');
    expect(service.extensionRecibida, 'jpg');
    expect(vm.newPhoto?.storagePath, 'uid-1/foto.jpg');
  });

  testWidgets('un recorte real se sube como PNG y reemplaza la foto', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final carpeta = Directory.systemTemp.createTempSync('stylemate_cutout');
    addTearDown(() {
      if (carpeta.existsSync()) {
        carpeta.deleteSync(recursive: true);
      }
    });
    final ruta = '${carpeta.path}${Platform.pathSeparator}foto.jpg';
    File(ruta).writeAsBytesSync(<int>[0xFF, 0xD8, 0xFF]);
    // Cabecera PNG: el recorte conserva transparencia, nunca se reencoda JPG.
    final recorte = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47]);

    final service = _FotoService();
    final remover = _RemoverFijo(recorte);
    final vm = RegisterViewModel(
      garmentService: service,
      uid: 'uid-1',
      photo: const PreparedPhoto(localPath: '', storagePath: '', signedUrl: ''),
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const Scaffold(body: Text('registro')),
        ),
        home: RegisterScreen(
          viewModel: vm,
          backgroundRemover: remover,
          backgroundRemoval: _LocalFijo(null),
          picker: _Picker(
            PhotoPickResult(
              PhotoPickStatus.picked,
              localPath: ruta,
              extension: 'jpg',
              bytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // La escritura del PNG es E/S real dentro del handler: se toca dentro de
    // `runAsync` para que el bucle real drene la operación.
    await tester.runAsync(() async {
      await tester.tap(
        find.byKey(const ValueKey<String>('register-tomar-foto')),
      );
      for (var i = 0; i < 150 && service.extensionRecibida == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(service.extensionRecibida, 'png');
    // La copia temporal contiene exactamente el PNG recortado.
    expect(File(ruta).readAsBytesSync(), recorte);
  });

  group('TASK-133 — cadena nativo → local → original', () {
    Future<String> rutaTemporal(List<int> contenido) async {
      final carpeta = Directory.systemTemp.createTempSync('stylemate_fondo');
      addTearDown(() {
        if (carpeta.existsSync()) {
          carpeta.deleteSync(recursive: true);
        }
      });
      final ruta = '${carpeta.path}${Platform.pathSeparator}foto.jpg';
      File(ruta).writeAsBytesSync(contenido);
      return ruta;
    }

    /// Registro (no edición): «Tomar foto» llama a la cadena de recorte
    /// directamente, sin hoja intermedia. La navegación posterior se absorbe
    /// con una ruta de reemplazo.
    Future<void> montarRegistro(
      WidgetTester tester, {
      required _FotoService service,
      required BackgroundRemover nativo,
      required BackgroundRemovalPort local,
      required String ruta,
    }) async {
      tester.view.physicalSize = const Size(1200, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final vm = RegisterViewModel(
        garmentService: service,
        uid: 'uid-1',
        photo: const PreparedPhoto(
          localPath: '',
          storagePath: '',
          signedUrl: '',
        ),
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('registro')),
          ),
          home: RegisterScreen(
            viewModel: vm,
            backgroundRemover: nativo,
            backgroundRemoval: local,
            picker: _Picker(
              PhotoPickResult(
                PhotoPickStatus.picked,
                localPath: ruta,
                extension: 'jpg',
                bytes: File(ruta).readAsBytesSync(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Toma la foto dentro de `runAsync`: la escritura del PNG es E/S real y
    /// el bucle real debe poder drenarla (mismo patrón que crop_screen_test).
    Future<void> tomarFoto(WidgetTester tester, _FotoService service) async {
      final boton = find.byKey(const ValueKey<String>('register-tomar-foto'));
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(boton);
        for (var i = 0; i < 150 && service.extensionRecibida == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    testWidgets('nativo ok: no se invoca el respaldo local', (tester) async {
      final ruta = await rutaTemporal(<int>[0xFF, 0xD8, 0xFF]);
      final service = _FotoService();
      final nativo = _RemoverFijo(
        Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47]),
      );
      final local = _LocalFijo(null);
      await montarRegistro(
        tester,
        service: service,
        nativo: nativo,
        local: local,
        ruta: ruta,
      );

      await tomarFoto(tester, service);

      expect(nativo.llamadas, 1);
      expect(local.llamadas, 0);
      expect(service.extensionRecibida, 'png');
      expect(File(ruta).readAsBytesSync(), <int>[0x89, 0x50, 0x4E, 0x47]);
    });

    testWidgets('nativo falla y local ok: se sube el PNG del respaldo', (
      tester,
    ) async {
      final entrada = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0x01]);
      final ruta = await rutaTemporal(entrada);
      final localPng = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47, 1, 2]);
      final service = _FotoService();
      final nativo = _RemoverFijo(null);
      final local = _LocalFijo(
        BackgroundRemovalResult(bytes: localPng, removedFraction: 0.4),
      );
      await montarRegistro(
        tester,
        service: service,
        nativo: nativo,
        local: local,
        ruta: ruta,
      );

      await tomarFoto(tester, service);

      expect(nativo.llamadas, 1);
      expect(local.llamadas, 1);
      expect(local.bytesRecibidos, entrada);
      expect(service.extensionRecibida, 'png');
      expect(File(ruta).readAsBytesSync(), localPng);
    });

    testWidgets('nativo y local fallan: foto original y aviso discreto', (
      tester,
    ) async {
      final original = <int>[0xFF, 0xD8, 0xFF];
      final ruta = await rutaTemporal(original);
      final service = _FotoService();
      await montarRegistro(
        tester,
        service: service,
        nativo: _RemoverFijo(null),
        local: _LocalFijo(null),
        ruta: ruta,
      );

      await tomarFoto(tester, service);

      expect(service.extensionRecibida, 'jpg');
      expect(
        find.text('No se pudo quitar el fondo; se guardó la foto original'),
        findsOneWidget,
      );
      expect(File(ruta).readAsBytesSync(), original);
    });

    testWidgets('el respaldo local que lanza también conserva el original', (
      tester,
    ) async {
      final ruta = await rutaTemporal(<int>[0xFF, 0xD8, 0xFF]);
      final service = _FotoService();
      await montarRegistro(
        tester,
        service: service,
        nativo: _RemoverFijo(null),
        local: _LocalFijo(null, lanzar: true),
        ruta: ruta,
      );

      await tomarFoto(tester, service);

      expect(service.extensionRecibida, 'jpg');
      expect(
        find.text('No se pudo quitar el fondo; se guardó la foto original'),
        findsOneWidget,
      );
    });

    testWidgets('cadena real: el respaldo local deja transparencia PNG', (
      tester,
    ) async {
      final imagen = img.Image(width: 64, height: 64, numChannels: 3);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          final centro = x >= 16 && x < 48 && y >= 16 && y < 48;
          if (centro) {
            imagen.setPixelRgb(x, y, 60, 40, 200);
          } else {
            imagen.setPixelRgb(x, y, 255, 255, 255);
          }
        }
      }
      final entrada = Uint8List.fromList(img.encodePng(imagen));
      final ruta = await rutaTemporal(entrada);
      final service = _FotoService();
      await montarRegistro(
        tester,
        service: service,
        nativo: _RemoverFijo(null),
        local: const LocalBackgroundRemoval(useIsolate: false),
        ruta: ruta,
      );

      await tomarFoto(tester, service);

      expect(service.extensionRecibida, 'png');
      final guardada = img.decodeImage(File(ruta).readAsBytesSync());
      expect(guardada, isNotNull);
      // Esquina = fondo → alfa 0; centro = prenda → alfa 255.
      expect(guardada!.getPixel(0, 0).a, 0);
      expect(
        guardada.getPixel(guardada.width ~/ 2, guardada.height ~/ 2).a,
        255,
      );
      expect(
        find.text('No se pudo quitar el fondo; se guardó la foto original'),
        findsNothing,
      );
    });
  });
}
