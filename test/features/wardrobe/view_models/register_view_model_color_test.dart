import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

const PreparedPhoto photo = PreparedPhoto(
  localPath: '/tmp/foto.png',
  storagePath: 'uid-1/foto.png',
  signedUrl: 'https://firmado/foto.png',
);

class _RecordingService extends GarmentService {
  int insertCalls = 0;
  String? lastColorId;
  String? lastColor;
  String? lastNombre;
  String? lastSubcategoria;
  String? lastClima;
  List<String>? lastOcasiones;
  String? lastEstilo;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) async {
    insertCalls++;
    lastColorId = colorId;
    lastColor = color;
    lastNombre = nombreEtiqueta;
    lastSubcategoria = subcategoria;
    lastClima = clima;
    lastOcasiones = ocasiones;
    lastEstilo = estilo;
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

RegisterViewModel _buildVm(
  _RecordingService service, {
  bool withBytes = true,
}) => RegisterViewModel(
  garmentService: service,
  uid: 'uid-1',
  photo: photo,
  photoBytes: withBytes ? Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]) : null,
);

void main() {
  group(
    'RegisterViewModel — color 100 % manual (sin detección automática)',
    () {
      test('elegir en la paleta guarda todos los metadatos', () async {
        final service = _RecordingService();
        final vm = _buildVm(service);
        addTearDown(vm.dispose);

        vm.setColorId('azul');
        vm
          ..setCategoria('blusas-tops')
          ..setNombreEtiqueta('Blusa azul')
          ..setEstilo('casual')
          ..setClima(<String>{'templado'})
          ..setOcasiones(<String>{'trabajo', 'diario'})
          ..setSubcategoria(null);
        expect(await vm.save(), isTrue);

        expect(service.insertCalls, 1);
        expect(service.lastColorId, 'azul');
        expect(service.lastColor, 'Azul');
        expect(service.lastNombre, 'Blusa azul');
        expect(service.lastEstilo, 'casual');
        expect(service.lastClima, 'templado');
        expect(service.lastOcasiones, <String>['trabajo', 'diario']);
      });

      test('sin bytes el formulario sigue funcionando y no hay detección', () {
        final vm = _buildVm(_RecordingService(), withBytes: false);
        addTearDown(vm.dispose);

        expect(vm.status, RegisterState.form);
        vm.setColorId('rojo');
        expect(vm.form.colorDominante, 'rojo');
      });

      test(
        'setCustomColor guarda el nombre exacto y el slug estable',
        () async {
          final service = _RecordingService();
          final vm = _buildVm(service);
          addTearDown(vm.dispose);

          vm.setCustomColor('  Rosa pastel  ');

          expect(vm.customColorError, isNull);
          expect(vm.form.color, 'Rosa pastel');
          expect(vm.form.colorId, 'rosa-pastel');

          vm.setCategoria('blusas-tops');
          expect(await vm.save(), isTrue);
          expect(service.lastColor, 'Rosa pastel');
          expect(service.lastColorId, 'rosa-pastel');
        },
      );

      test('entrada inválida no cambia el formulario y expone el error', () {
        final vm = _buildVm(_RecordingService());
        addTearDown(vm.dispose);

        vm.setColorId('rojo');
        final antes = vm.form;

        vm.setCustomColor('   ');
        expect(vm.customColorError, WardrobeMessages.customColorEmpty);
        expect(vm.form, same(antes));
        expect(vm.form.colorId, 'rojo');

        vm.setCustomColor('123');
        expect(vm.customColorError, WardrobeMessages.customColorInvalid);
        expect(vm.form, same(antes));
      });

      test('setColorLibre acepta cualquier texto no vacío con su slug', () {
        final vm = _buildVm(_RecordingService());
        addTearDown(vm.dispose);

        vm.setColorLibre('  12345  ');
        expect(vm.form.color, '12345');
        expect(vm.form.colorId, '12345');
        expect(vm.customColorError, isNull);

        // Vacío: no toca el color ya confirmado.
        vm.setColorLibre('   ');
        expect(vm.form.color, '12345');
        expect(vm.form.colorId, '12345');
      });

      test('paleta usa etiqueta legible; limpiarColor quita ambos valores', () {
        final vm = _buildVm(_RecordingService());
        addTearDown(vm.dispose);

        vm.setColorId('azul');
        expect(vm.form.color, 'Azul');
        expect(vm.form.colorId, 'azul');
        expect(vm.form.colorValue, 'Azul');
        expect(vm.form.colorDominante, 'azul');

        vm.setCustomColor('Azul marino');
        expect(vm.form.color, 'Azul marino');
        expect(vm.form.colorDominante, 'azul-marino');

        vm.limpiarColor();
        expect(vm.form.color, isEmpty);
        expect(vm.form.colorId, isNull);
        expect(vm.form.colorValue, isNull);
        expect(vm.form.colorDominante, isNull);
        expect(vm.customColorError, isNull);
      });

      test('elegir un chip tras un error descarta el mensaje', () {
        final vm = _buildVm(_RecordingService());
        addTearDown(vm.dispose);

        vm.setCustomColor('');
        expect(vm.customColorError, isNotNull);
        vm.setColorId('verde');
        expect(vm.customColorError, isNull);
      });
    },
  );
}
