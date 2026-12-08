import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';

Widget _app(Widget child) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 120, height: 120, child: child)),
  ),
);

List<Color> _fondosDeFoto(WidgetTester tester) => tester
    .widgetList<ColoredBox>(
      find.descendant(
        of: find.byType(StyleMatePhoto),
        matching: find.byType(ColoredBox),
      ),
    )
    .map((caja) => caja.color)
    .toList();

void main() {
  // TASK-140: tras quitar el fondo de una prenda (PNG transparente), lo que
  // queda detrás debe ser blanco, nunca el lavanda de surfaceVariant.
  testWidgets('la foto usa fondo blanco por defecto', (tester) async {
    await tester.pumpWidget(_app(const StyleMatePhoto(imageUrl: null)));

    final fondos = _fondosDeFoto(tester);
    expect(fondos, isNotEmpty);
    expect(fondos, everyElement(StyleMateTheme.complementary));
    expect(fondos, isNot(contains(StyleMateColors.surfaceVariant)));
  });

  testWidgets('una pantalla puede pedir otro fondo explícito', (tester) async {
    await tester.pumpWidget(
      _app(
        const StyleMatePhoto(
          imageUrl: null,
          backgroundColor: StyleMateColors.surfaceSubtle,
        ),
      ),
    );

    final fondos = _fondosDeFoto(tester);
    expect(fondos, isNotEmpty);
    expect(fondos, everyElement(StyleMateColors.surfaceSubtle));
  });
}
