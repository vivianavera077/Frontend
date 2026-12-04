import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/disponibilidad_view_model.dart';
import 'package:stylemate/features/wardrobe/views/disponibilidad_selector.dart';

class _Service extends GarmentService {
  int calls = 0;
  String? lastValor;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> setDisponibilidad({
    required String uid,
    required String id,
    required String valor,
  }) async {
    calls++;
    lastValor = valor;
    // La UPDATE real no devuelve URL firmada ni cambia `activa`.
    return Garment(
      id: id,
      photoPath: 'uid/g.jpg',
      categoria: 'faldas',
      createdAt: DateTime(2026),
      photoUrl: 'https://firmado/g.jpg',
      activa: false,
      disponibilidad: valor,
    );
  }
}

Garment _prestada() => Garment(
  id: 'g-1',
  photoPath: 'uid/g.jpg',
  categoria: 'faldas',
  createdAt: DateTime(2026),
  photoUrl: 'https://firmado/g.jpg',
  activa: false,
  disponibilidad: Disponibilidad.prestada,
);

void main() {
  test('RF-219(c): «Marcar disponible» reutiliza el setter sin revivir la baja '
      'ni perder la foto', () async {
    final service = _Service();
    final vm = DisponibilidadViewModel(
      garmentService: service,
      uid: 'u',
      initialGarment: _prestada(),
    );

    expect(await vm.cambiar(Disponibilidad.disponible), isTrue);
    expect(service.calls, 1);
    expect(service.lastValor, Disponibilidad.disponible);
    expect(vm.valor, Disponibilidad.disponible);
    expect(vm.etiqueta, 'Disponible');
    expect(vm.garment.activa, isFalse);
    expect(vm.garment.photoUrl, 'https://firmado/g.jpg');
  });

  testWidgets(
    'RF-219(a): distintivo textual legible y acción visible en la tarjeta',
    (tester) async {
      final service = _Service();
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: Scaffold(
            body: DisponibilidadSelector(
              garmentService: service,
              uid: 'u',
              garment: _prestada(),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('disponibilidad-etiqueta-g-1')),
        findsOneWidget,
      );
      expect(find.text('Prestada'), findsOneWidget);
      final marcar = find.byKey(
        const ValueKey<String>('marcar-disponible-g-1'),
      );
      expect(marcar, findsOneWidget);

      await tester.tap(marcar);
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(service.lastValor, 'disponible');
      expect(find.text('Disponible'), findsOneWidget);
      expect(marcar, findsNothing);
    },
  );
}
