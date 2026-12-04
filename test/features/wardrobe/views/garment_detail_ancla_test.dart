import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';

import '../../outfit/support/fakes_outfit_engine.dart';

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
    expect(find.text('¿Con qué puedo combinar esta prenda?'), findsOneWidget);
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
}
