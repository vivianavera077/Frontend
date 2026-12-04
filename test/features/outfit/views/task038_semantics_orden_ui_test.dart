import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-038 (observación 17): el orden de traversal accesible debe ser
/// título → ayuda → «En uso» → opciones/estado vacío → «Cancelar», sin tocar
/// el diseño ya aprobado. El foco inicial sigue en «Cancelar» por ser la
/// excepción documentada en la spec de DIS.

const String _ayuda =
    'Elige otra prenda compatible de tu armario. Tu prenda principal y las '
    'demás piezas siguen igual.';

OutfitContext _contexto(List<Garment> inventario) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 27),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventario,
  anclaId: 'top',
  tipoCalzado: 'tenis',
);

List<Garment> _inventario({bool conAlternativa = true}) => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
  ).copyWith(nombreEtiqueta: 'Blusa ancla'),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
  ).copyWith(nombreEtiqueta: 'Pantalón'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
  ).copyWith(nombreEtiqueta: 'Tenis actuales'),
  if (conAlternativa)
    prendaMotor(
      'z-azules',
      categoria: 'calzado',
      subcategoria: 'tenis',
    ).copyWith(
      nombreEtiqueta: 'Tenis azules',
      photoUrl: 'https://fotos.stylemate.test/z-azules.jpg',
    ),
];

Future<void> _abrirSelector(WidgetTester tester, OutfitContext contexto) async {
  final vm = OutfitResultsViewModel(contexto: contexto);
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: contexto),
        viewModel: vm,
      ),
    ),
  );
  await tester.pumpAndSettle();
  final boton = find.byKey(const ValueKey<String>('cambiar-prenda-calzado'));
  expect(boton, findsOneWidget);
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey<String>('selector-panel')), findsOneWidget);
}

/// Etiquetas del árbol Semantics real, en orden de recorrido (depth-first).
List<String> _etiquetasSemantics(WidgetTester tester) {
  final raiz =
      tester.binding.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
  expect(raiz, isNotNull, reason: 'debe existir un árbol Semantics');
  final etiquetas = <String>[];
  void visitar(SemanticsNode nodo) {
    if (nodo.label.isNotEmpty) {
      etiquetas.add(nodo.label);
    }
    nodo.visitChildren((hijo) {
      visitar(hijo);
      return true;
    });
  }

  visitar(raiz!);
  return etiquetas;
}

/// Índice de un elemento en un recorrido depth-first del árbol de widgets.
/// `Finder.evaluate()` ya devuelve los elementos en orden de árbol, pero
/// comparar índices de dos finders distintos exige una lista común.
int _indiceEnArbol(WidgetTester tester, Finder finder) {
  final objetivo = finder.evaluate().single;
  final elementos = <Element>[];
  void visitar(Element elemento) {
    elementos.add(elemento);
    elemento.visitChildren(visitar);
  }

  final raiz = tester.binding.rootElement;
  expect(raiz, isNotNull);
  visitar(raiz!);
  final indice = elementos.indexOf(objetivo);
  expect(
    indice,
    greaterThanOrEqualTo(0),
    reason: 'el elemento buscado debe estar montado en el árbol',
  );
  return indice;
}

void main() {
  testWidgets(
    'nodos Semantics presentes y «Cancelar sin cambios» después de «En uso»',
    (tester) async {
      final contexto = _contexto(_inventario());
      await _abrirSelector(tester, contexto);
      // `testWidgets` ya habilita Semantics de forma predeterminada en Flutter
      // 3.50 y gestiona su propio handle; basta un frame para publicar nodos.
      await tester.pump();

      // Nodos accesibles relevantes (etiquetas acordadas, sin IDs ni rutas).
      expect(find.bySemanticsLabel('Cancelar sin cambios'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^En uso: ')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Elegir ')), findsWidgets);
      expect(find.text('Cambiar calzado'), findsOneWidget);
      expect(find.text(_ayuda), findsOneWidget);

      // Comprobación directa del orden en el árbol Semantics, no solo de keys.
      final etiquetas = _etiquetasSemantics(tester);
      final enUso = etiquetas.indexWhere((e) => e.startsWith('En uso:'));
      final opcion = etiquetas.indexWhere((e) => e.startsWith('Elegir '));
      final cancelar = etiquetas.indexOf('Cancelar sin cambios');
      expect(enUso, greaterThanOrEqualTo(0));
      expect(opcion, greaterThan(enUso));
      expect(
        cancelar,
        greaterThan(opcion),
        reason: 'obs. 17: el recorrido accesible debe terminar en Cancelar',
      );
      expect(
        etiquetas.indexOf('Cambiar calzado\n$_ayuda'),
        lessThan(enUso),
        reason: 'título y ayuda se leen antes de la prenda en uso',
      );
    },
  );

  testWidgets('estado vacío: «Cancelar» tampoco precede a «En uso»', (
    tester,
  ) async {
    final contexto = _contexto(_inventario(conAlternativa: false));
    await _abrirSelector(tester, contexto);
    // `testWidgets` ya habilita Semantics de forma predeterminada en Flutter
    // 3.50 y gestiona su propio handle; basta un frame para publicar nodos.
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('selector-vacio-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('selector-vacio-2')),
      findsOneWidget,
    );

    final etiquetas = _etiquetasSemantics(tester);
    final enUso = etiquetas.indexWhere((e) => e.startsWith('En uso:'));
    final vacio = etiquetas.indexWhere(
      (e) => e.contains('No hay otra prenda que encaje aquí.'),
    );
    final cancelar = etiquetas.indexOf('Cancelar sin cambios');
    expect(enUso, greaterThanOrEqualTo(0));
    expect(vacio, greaterThanOrEqualTo(0));
    expect(cancelar, greaterThan(enUso));

    // Los textos del estado vacío no llevan Semantics propio: Flutter los
    // fusiona con el nodo de la cabecera. Se comprueba el orden lógico en el
    // árbol de widgets, que es lo que rige la colocación y el foco.
    final badge = _indiceEnArbol(
      tester,
      find.byKey(const ValueKey<String>('selector-badge-en-uso')),
    );
    final textoVacio = _indiceEnArbol(
      tester,
      find.byKey(const ValueKey<String>('selector-vacio-2')),
    );
    final botonCancelar = _indiceEnArbol(
      tester,
      find.byKey(const ValueKey<String>('selector-cancelar')),
    );
    expect(badge, lessThan(textoVacio));
    expect(textoVacio, lessThan(botonCancelar));
  });

  testWidgets(
    'foco inicial en «Cancelar» y posición visual intacta (top 12, right 12)',
    (tester) async {
      final contexto = _contexto(_inventario());
      await _abrirSelector(tester, contexto);

      final cancelar = find.byKey(const ValueKey<String>('selector-cancelar'));
      expect(cancelar, findsOneWidget);
      expect(tester.widget<TextButton>(cancelar).autofocus, isTrue);

      final foco = tester.binding.focusManager.primaryFocus;
      expect(
        foco,
        isNotNull,
        reason: 'el botón con autofocus debe tomar el foco',
      );
      final elementoFoco = foco!.context as Element?;
      final objetivo = cancelar.evaluate().single;
      var focoEnCancelar = elementoFoco == objetivo;
      elementoFoco?.visitAncestorElements((ancestro) {
        if (ancestro == objetivo) {
          focoEnCancelar = true;
        }
        return true;
      });
      expect(focoEnCancelar, isTrue);

      final pila = find.descendant(
        of: find.byKey(const ValueKey<String>('selector-panel')),
        matching: find.byType(Stack),
      );
      expect(pila, findsWidgets);
      final rectPila = tester.getRect(pila.first);
      final rectBoton = tester.getRect(cancelar);
      expect(rectBoton.top, closeTo(rectPila.top + 12, 1.0));
      expect(rectBoton.right, closeTo(rectPila.right - 12, 1.0));
      expect(rectBoton.height, closeTo(48, 1.0));

      // Orden también en el árbol de widgets por claves (sin regresión visual).
      final titulo = _indiceEnArbol(
        tester,
        find.byKey(const ValueKey<String>('selector-titulo')),
      );
      final ayuda = _indiceEnArbol(
        tester,
        find.byKey(const ValueKey<String>('selector-ayuda')),
      );
      final enUso = _indiceEnArbol(
        tester,
        find.byKey(const ValueKey<String>('selector-badge-en-uso')),
      );
      final indiceCancelar = _indiceEnArbol(tester, cancelar);
      expect(titulo, lessThan(ayuda));
      expect(ayuda, lessThan(enUso));
      expect(enUso, lessThan(indiceCancelar));
    },
  );
}
