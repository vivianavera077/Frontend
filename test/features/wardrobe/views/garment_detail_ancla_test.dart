import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';

import '../../outfit/support/fakes_outfit_engine.dart';

class _Servicio extends GarmentService {
  _Servicio(this.prendas);

  final List<Garment> prendas;

  @override
  Future<List<Garment>> listMine(String uid) async => prendas;

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

void main() {
  testWidgets('P15 ofrece combinar y navega a P18 con la prenda como ancla', (
    tester,
  ) async {
    final garment = prendaMotor(
      'ancla-1',
      categoria: 'blusas-tops',
      disponibilidad: Disponibilidad.lavanderia,
    ).copyWith(nombreEtiqueta: 'Mi blusa');
    final navegador = GlobalKey<NavigatorState>();
    var llamado = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        navigatorKey: navegador,
        home: GarmentDetailScreen(
          garment: garment,
          // Aun en lavandería el botón está disponible: el aviso se muestra
          // en el asistente, sin cambiar el estado de la prenda.
          onCombinar: () {
            llamado = true;
            navegador.currentState!.pushNamed('/generar', arguments: garment);
          },
        ),
        routes: <String, WidgetBuilder>{
          '/generar': (contexto) {
            final recibido =
                ModalRoute.of(contexto)?.settings.arguments as Garment?;
            return Scaffold(body: Text('Recibido: ${recibido?.id ?? 'sin'}'));
          },
        },
      ),
    );
    await tester.pumpAndSettle();

    final boton = find.byKey(const ValueKey<String>('garment-combinar'));
    expect(boton, findsOneWidget);
    // TASK-125: el robotito indica que el asistente genera el outfit; la
    // acción se conserva por semántica.
    expect(
      find.descendant(
        of: boton,
        matching: find.byIcon(Icons.smart_toy_outlined),
      ),
      findsOneWidget,
    );
    // Las acciones quedan debajo de la ficha, no pegadas a la foto.
    expect(
      tester.getTopLeft(boton).dy,
      greaterThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey<String>('garment-detail-metadata')),
            )
            .dy,
      ),
    );
    expect(
      tester
          .widget<InkWell>(
            find.descendant(of: boton, matching: find.byType(InkWell)),
          )
          .onTap,
      isNotNull,
    );

    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(llamado, isTrue);
    expect(find.text('Recibido: ancla-1'), findsOneWidget);
  });

  testWidgets('sin callback, «Generar» abre el asistente con el armario', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final garment = prendaMotor(
      'ancla-2',
      categoria: 'blusas-tops',
      disponibilidad: Disponibilidad.disponible,
    ).copyWith(nombreEtiqueta: 'Mi blusa');

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: GarmentDetailScreen(
          garment: garment,
          garmentService: _Servicio(<Garment>[garment]),
          uid: 'u-1',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boton = find.byKey(const ValueKey<String>('garment-combinar'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(find.byType(AssistantChatSheet), findsOneWidget);
  });
}
