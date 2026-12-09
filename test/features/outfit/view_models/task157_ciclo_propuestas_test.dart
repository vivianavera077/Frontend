import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/generate_outfit_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

class _PuertoFalso implements GenerateOutfitPort {
  _PuertoFalso({this.falla = false, this.idInventado});

  bool falla;
  String? idInventado;
  int llamadas = 0;
  final List<Set<String>> excluidas = <Set<String>>[];

  @override
  Future<GenerateOutfitRespuesta> generar({
    String? clima,
    List<String> estilo = const <String>[],
    Set<String> excluirFirmas = const <String>{},
  }) async {
    llamadas++;
    excluidas.add(<String>{...excluirFirmas});
    if (falla) {
      throw const GenerateOutfitErrorServidor();
    }
    return GenerateOutfitRespuesta(
      propuestas: <GenerateOutfitPropuesta>[
        for (var i = 0; i < 5; i++)
          GenerateOutfitPropuesta(
            id: 'tanda-$llamadas-prop-$i',
            prendas: <GenerateOutfitPrenda>[
              GenerateOutfitPrenda(garmentId: 'top-1', rol: 'superior'),
              GenerateOutfitPrenda(
                garmentId: 'pantalon-${i + 1}',
                rol: 'inferior',
              ),
              GenerateOutfitPrenda(
                garmentId: idInventado ?? 'z-tenis',
                rol: 'calzado',
              ),
            ],
            explicacion: 'Conjunto $i',
          ),
      ],
    );
  }
}

Future<OutfitGenerationViewModel> _vm(GenerateOutfitPort puerto) async {
  final prendas = <Garment>[
    prendaMotor('top-1', categoria: 'blusas-tops'),
    for (var i = 1; i <= 5; i++)
      prendaMotor('pantalon-$i', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
  ];
  final wardrobe = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await wardrobe.load();
  final vm = OutfitGenerationViewModel(
    uid: 'u-1',
    wardrobe: wardrobe,
    generateService: puerto,
  );
  vm.setClima('templado');
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test(
    'el ciclo 2..5 no pide al backend; tras la quinta pide otra tanda',
    () async {
      final puerto = _PuertoFalso();
      final vm = await _vm(puerto);

      expect(await vm.generarPropuestasRemotas(), isTrue);
      expect(puerto.llamadas, 1);
      expect(vm.usandoPropuestasRemotas, isTrue);
      expect(vm.posicionRemota, 'Opción 1 de 5');

      for (var opcion = 2; opcion <= 5; opcion++) {
        await vm.siguientePropuestaRemota();
        expect(puerto.llamadas, 1, reason: 'sin petición en la opción $opcion');
        expect(vm.posicionRemota, 'Opción $opcion de 5');
      }

      await vm.siguientePropuestaRemota();
      expect(puerto.llamadas, 2, reason: 'la sexta rechazada pide otra tanda');
      expect(vm.posicionRemota, 'Opción 1 de 5');
      // Las cinco vistas viajan como firmas excluidas.
      expect(puerto.excluidas.last, hasLength(5));
    },
  );

  test('si el backend falla, avisa y no activa la lista remota', () async {
    final puerto = _PuertoFalso(falla: true);
    final vm = await _vm(puerto);

    expect(await vm.generarPropuestasRemotas(), isFalse);
    expect(vm.usandoPropuestasRemotas, isFalse);
    expect(vm.avisoGeneracion, OutfitGenerationViewModel.mensajeRespaldoLocal);
  });

  test('un ID ajeno al inventario activa el respaldo', () async {
    final puerto = _PuertoFalso(idInventado: 'prenda-de-otra-cuenta');
    final vm = await _vm(puerto);

    expect(await vm.generarPropuestasRemotas(), isFalse);
    expect(vm.usandoPropuestasRemotas, isFalse);
  });
}
