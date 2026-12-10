import 'dart:async';
import 'dart:convert';

// TASK-009: mismo patrón que la pantalla para comparar los iconos reales.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/chat_memory_service.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

/// Observador mínimo para comprobar que la flecha no apila ni duplica rutas.
class _ObservadorP18 extends NavigatorObserver {
  final List<String> pushes = <String>[];
  final List<String> pops = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes.add(route.settings.name ?? 'sin-nombre');
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops.add(route.settings.name ?? 'sin-nombre');
    super.didPop(route, previousRoute);
  }
}

/// Chat sin red: responde al instante, falla a propósito o espera un Completer.
class _ChatFalso implements ChatPort {
  _ChatFalso({
    this.respuesta = 'Respuesta del asistente',
    this.outfitData,
    this.error,
  });

  final String respuesta;
  final OutfitData? outfitData;
  final ChatException? error;
  Completer<ChatRespuesta>? pendiente;
  final List<List<ChatMensaje>> llamadas = <List<ChatMensaje>>[];

  @override
  Future<ChatRespuesta> responder(List<ChatMensaje> mensajes) {
    llamadas.add(List<ChatMensaje>.of(mensajes));
    final espera = pendiente;
    if (espera != null) {
      return espera.future;
    }
    final fallo = error;
    if (fallo != null) {
      return Future<ChatRespuesta>.error(fallo);
    }
    return Future<ChatRespuesta>.value(
      ChatRespuesta(message: respuesta, outfitData: outfitData),
    );
  }
}

Future<OutfitGenerationViewModel> _cargado({List<Garment>? prendas}) async {
  final service = FakeOutfitGarmentService(
    prendas ?? <Garment>[prendaDePrueba('a')],
  );
  final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
  await wardrobe.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
}

Widget _app(
  OutfitGenerationViewModel viewModel, {
  ChatPort? chatService,
  ChatMemoryService? chatMemory,
  DateTime Function()? reloj,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  locale: const Locale('es'),
  supportedLocales: const <Locale>[Locale('es')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: GenerateOutfitScreen(
    viewModel: viewModel,
    chatService: chatService,
    chatMemory: chatMemory,
    reloj: reloj ?? DateTime.now,
  ),
  // P19 mínima para los caminos de generación (no se prueba aquí su contenido).
  onGenerateRoute: (settings) => MaterialPageRoute<void>(
    settings: settings,
    builder: (_) => const Scaffold(body: Text('P19 de prueba')),
  ),
);

Color? _fondoDe(WidgetTester tester, String texto) {
  final contenedores = tester.widgetList<Container>(
    find.ancestor(of: find.text(texto), matching: find.byType(Container)),
  );
  for (final contenedor in contenedores) {
    final decoracion = contenedor.decoration;
    if (decoracion is BoxDecoration && decoracion.color != null) {
      return decoracion.color;
    }
    if (contenedor.color != null) {
      return contenedor.color;
    }
  }
  return null;
}

const String _bienvenida =
    'Hola, ¿qué ocasión tienes hoy? Puedo armar un look con tus prendas '
    'disponibles o planificar tu semana.';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('cabecera Old Money: regreso y engranaje, SM, Estilista IA', (
    tester,
  ) async {
    final vm = await _cargado(
      prendas: <Garment>[prendaDePrueba('a'), prendaDePrueba('b')],
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    final volver = find.byKey(const ValueKey<String>('volver-generar-outfit'));
    final engranaje = find.byKey(const ValueKey<String>('chat-retencion'));
    final monograma = find.byKey(const ValueKey<String>('chat-monograma'));
    expect(volver, findsOneWidget);
    expect(engranaje, findsOneWidget);
    expect(monograma, findsOneWidget);
    expect(find.text('SM'), findsOneWidget);
    expect(find.text('Estilista IA'), findsOneWidget);
    expect(find.text('Atelier personal'), findsOneWidget);
    // El diseño anterior se retira por completo de la cabecera.
    expect(
      find.byKey(const ValueKey<String>('chat-avatar-robot')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('chat-editar')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('chat-subtitulo-conexion')),
      findsNothing,
    );
    // Regreso y engranaje a la izquierda; el monograma queda centrado.
    final centroSm = tester.getCenter(monograma);
    expect(
      tester.getCenter(volver).dx,
      lessThan(tester.getCenter(engranaje).dx),
    );
    expect(tester.getCenter(engranaje).dx, lessThan(centroSm.dx));
  });

  testWidgets('bienvenida inicial sin el guion de fecha anterior', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.text(_bienvenida), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chat-hoy')), findsNothing);
    expect(find.byKey(const ValueKey<String>('chat-sin-fecha')), findsNothing);
  });

  testWidgets('burbujas: usuaria café a la derecha y asistente crema', (
    tester,
  ) async {
    final vm = await _cargado();
    final chat = _ChatFalso(respuesta: 'Claro, dime la ocasión.');
    await tester.pumpWidget(_app(vm, chatService: chat));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Hola',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    expect(_fondoDe(tester, 'Hola'), const Color(0xFF3E2723));
    final textoUsuaria = tester.widget<Text>(find.text('Hola'));
    expect(textoUsuaria.style?.color, StyleMateColors.oldMoneyCream);
    final alineacion = tester.widget<Align>(
      find.ancestor(of: find.text('Hola'), matching: find.byType(Align)).first,
    );
    expect(alineacion.alignment, Alignment.centerRight);

    expect(_fondoDe(tester, _bienvenida), StyleMateColors.oldMoneyCream);
    final textoBot = tester.widget<Text>(find.text(_bienvenida));
    expect(textoBot.style?.color, StyleMateColors.oldMoneyText);
    final burbujaBot = tester.widget<Container>(
      find
          .ancestor(
            of: find.text(_bienvenida),
            matching: find.byType(Container),
          )
          .first,
    );
    final borde = (burbujaBot.decoration! as BoxDecoration).border! as Border;
    expect(borde.top.color, StyleMateColors.oldMoneyGold);
  });

  testWidgets('barra Old Money: hint, sin adjuntar, micrófono y enviar', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.text('Pregúntale a tu estilista...'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chat-adjuntar')), findsNothing);
    expect(find.byIcon(flutter.Icons.attach_file), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('chat-microfono')),
      findsOneWidget,
    );
    // Micrófono real de la referencia; ya no el clip ni el matiz anterior.
    expect(find.byIcon(flutter.Icons.mic), findsOneWidget);
    expect(find.byIcon(flutter.Icons.mic_none), findsNothing);
    // El icono de destellos ya no vive dentro de la barra de texto.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('chat-entrada')),
        matching: find.byIcon(flutter.Icons.auto_awesome),
      ),
      findsNothing,
    );
    final enviar = find.byKey(const ValueKey<String>('chat-enviar'));
    expect(enviar, findsOneWidget);
    expect(
      find.descendant(
        of: enviar,
        matching: find.byIcon(flutter.Icons.arrow_upward),
      ),
      findsOneWidget,
    );
    final material = tester.widget<Material>(
      find.ancestor(of: enviar, matching: find.byType(Material)).first,
    );
    expect(material.shape, isA<CircleBorder>());
    expect(material.color, StyleMateColors.oldMoneyGold);
  });

  testWidgets('los chips rápidos retirados ya no existen', (tester) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    for (final clave in <String>[
      'chat-chip-dame-consejo',
      'generar-outfit-chat',
      'chat-chip-otro-look',
    ]) {
      expect(find.byKey(ValueKey<String>(clave)), findsNothing, reason: clave);
    }
    expect(find.text('Dame un consejo'), findsNothing);
    expect(find.text('Generar outfit'), findsNothing);
  });

  testWidgets('enviar un mensaje pide respuesta real y limpia la entrada', (
    tester,
  ) async {
    final vm = await _cargado();
    final chat = _ChatFalso(respuesta: 'El morado te queda bien');
    await tester.pumpWidget(_app(vm, chatService: chat));

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Quiero algo casual',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    expect(find.text('Quiero algo casual'), findsOneWidget);
    expect(find.text('El morado te queda bien'), findsOneWidget);
    expect(chat.llamadas, hasLength(1));
    expect(chat.llamadas.single.single.content, 'Quiero algo casual');
    final entrada = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('chat-entrada')),
    );
    expect(entrada.controller?.text, isEmpty);
  });

  testWidgets('la tarjeta se muestra solo si llega outfit_data', (
    tester,
  ) async {
    final vm = await _cargado();
    final conOutfit = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Casual',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(_app(vm, chatService: conOutfit));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      '¿Qué me pongo para una cita?',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('chat-outfit-tarjeta')),
      findsOneWidget,
    );
    expect(find.text('Propuesta · 1 prenda'), findsOneWidget);

    // Sin outfit_data no hay tarjeta. Se limpia la memoria del caso anterior:
    // mismo uid y mismo almacenamiento simulado dentro del test.
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final sinOutfit = _ChatFalso(respuesta: 'Hola, ¿en qué te ayudo?');
    final vm2 = await _cargado();
    await tester.pumpWidget(_app(vm2, chatService: sinOutfit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Hola',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-tarjeta')),
      findsNothing,
    );
  });

  testWidgets('la fecha de la tarjeta se fija en el ViewModel', (tester) async {
    final vm = await _cargado();
    final chat = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Cita',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(_app(vm, chatService: chat));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      '¿Qué me pongo para una cita?',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    final boton = find.byKey(
      const ValueKey<String>('chat-outfit-elegir-fecha'),
    );
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(find.text('ACEPTAR'), findsOneWidget);
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();

    expect(vm.fecha, isNotNull);
  });

  testWidgets('la fecha del mensaje se reconoce en la tarjeta', (tester) async {
    final vm = await _cargado();
    final chat = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Jueves',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(
      _app(vm, chatService: chat, reloj: () => DateTime(2026, 12, 10, 9)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Ármame un look para el próximo jueves',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    expect(find.text('Agendar · Jue 17 dic'), findsOneWidget);
    expect(find.text('Elegir fecha'), findsNothing);

    final boton = find.byKey(
      const ValueKey<String>('chat-outfit-elegir-fecha'),
    );
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();

    expect(vm.fecha, DateTime(2026, 12, 17));
  });

  testWidgets('sin fecha reconocida el botón pide elegirla', (tester) async {
    final vm = await _cargado();
    final chat = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Cita',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(
      _app(vm, chatService: chat, reloj: () => DateTime(2026, 12, 10, 9)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      '¿Qué me pongo para una cita?',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    expect(find.text('Elegir fecha'), findsOneWidget);
    expect(find.textContaining('Agendar ·'), findsNothing);
  });

  testWidgets('Cambiar envía «Otro look» al mismo flujo del chat', (
    tester,
  ) async {
    final vm = await _cargado();
    final chat = _ChatFalso(
      respuesta: 'Otro look para ti.',
      outfitData: const OutfitData(
        titulo: 'Casual',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(_app(vm, chatService: chat));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Quiero algo casual',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();
    expect(chat.llamadas, hasLength(1));

    final cambiar = find.byKey(
      const ValueKey<String>('chat-outfit-cambiar-prenda'),
    );
    await tester.ensureVisible(cambiar);
    await tester.pumpAndSettle();
    await tester.tap(cambiar);
    await tester.pumpAndSettle();

    expect(chat.llamadas, hasLength(2));
    expect(chat.llamadas.last.last.content, 'Otro look');
    expect(chat.llamadas.last.last.role, 'user');
    // La hoja de alternativas por prenda ya no se abre.
    expect(find.text('Cambiar prenda'), findsNothing);
  });

  testWidgets('tocar la tarjeta abre la vista grande y sus acciones siguen', (
    tester,
  ) async {
    final vm = await _cargado();
    final chat = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Casual',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
        ],
      ),
    );
    await tester.pumpWidget(_app(vm, chatService: chat));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Ármame un look',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('chat-outfit-titulo')));
    await tester.pumpAndSettle();

    final vista = find.byKey(
      const ValueKey<String>('chat-outfit-vista-completa'),
    );
    expect(vista, findsOneWidget);

    // «Cambiar» dentro de la vista grande usa el mismo flujo del chat.
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-outfit-vista-cambiar')),
    );
    await tester.pumpAndSettle();
    expect(chat.llamadas.last.last.content, 'Otro look');

    // La fecha de la vista grande abre el mismo calendario de la pantalla.
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-outfit-vista-fecha')),
    );
    await tester.pumpAndSettle();
    expect(find.text('ACEPTAR'), findsOneWidget);
    await tester.tap(find.text('ACEPTAR'));
    await tester.pumpAndSettle();
    expect(vm.fecha, isNotNull);

    await tester.tap(
      find.byKey(const ValueKey<String>('chat-outfit-cerrar-vista')),
    );
    await tester.pumpAndSettle();
    expect(vista, findsNothing);
  });

  testWidgets('a 320 dp el chat y la tarjeta no desbordan', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = await _cargado(
      prendas: <Garment>[
        prendaDePrueba('a'),
        prendaDePrueba('b'),
        prendaDePrueba('c'),
      ],
    );
    final chat = _ChatFalso(
      respuesta: 'Te armé este look.',
      outfitData: const OutfitData(
        titulo: 'Casual',
        prendas: <OutfitDataPrenda>[
          OutfitDataPrenda(garmentId: 'a', rol: 'superior'),
          OutfitDataPrenda(garmentId: 'b', rol: 'inferior'),
          OutfitDataPrenda(garmentId: 'c', rol: 'calzado'),
        ],
      ),
    );
    await tester.pumpWidget(
      _app(vm, chatService: chat, reloj: () => DateTime(2026, 12, 10)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('chat-entrada')),
      'Ármame un look para el jueves',
    );
    await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('chat-outfit-titulo')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('fechaSugeridaEnTexto reconoce hoy, mañana y el próximo día', () {
    // Jueves 10 de diciembre de 2026 como referencia.
    final ahora = DateTime(2026, 12, 10, 9);
    expect(
      fechaSugeridaEnTexto('¿Qué me pongo hoy?', ahora),
      DateTime(2026, 12, 10),
    );
    expect(fechaSugeridaEnTexto('Mejor mañana', ahora), DateTime(2026, 12, 11));
    expect(
      fechaSugeridaEnTexto('para el próximo jueves', ahora),
      DateTime(2026, 12, 17),
    );
    expect(
      fechaSugeridaEnTexto('un look de lunes', ahora),
      DateTime(2026, 12, 14),
    );
    expect(
      fechaSugeridaEnTexto('algo para el miércoles', ahora),
      DateTime(2026, 12, 16),
    );
    expect(fechaSugeridaEnTexto('sin fecha', ahora), isNull);
    expect(fechaSugeridaEnTexto('hoyos del pantalón', ahora), isNull);
  });

  testWidgets('accesibilidad: etiquetas y objetivos táctiles de 48 px', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    for (final clave in <String>[
      'chat-microfono',
      'chat-enviar',
      'chat-retencion',
      'volver-generar-outfit',
    ]) {
      final boton = find.byKey(ValueKey<String>(clave));
      expect(boton, findsOneWidget, reason: clave);
      expect(
        tester.getSize(boton).height,
        greaterThanOrEqualTo(48),
        reason: clave,
      );
      expect(
        tester.getSize(boton).width,
        greaterThanOrEqualTo(48),
        reason: clave,
      );
    }
    expect(
      find.bySemanticsLabel(RegExp('^Asistente de estilo:')),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('TASK-023: la flecha de P18 como ruta hace pop sin duplicar', (
    tester,
  ) async {
    final vm = await _cargado();
    final observador = _ObservadorP18();
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        navigatorObservers: <NavigatorObserver>[observador],
        home: const Scaffold(body: Text('origen-real')),
        onGenerateRoute: (settings) {
          if (settings.name != 'p18') {
            return null;
          }
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => GenerateOutfitScreen(viewModel: vm),
          );
        },
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('p18');
    await tester.pumpAndSettle();

    final volver = find.byKey(const ValueKey('volver-generar-outfit'));
    expect(volver, findsOneWidget);
    expect(tester.getSize(volver).width, 48);
    expect(tester.getSize(volver).height, 48);
    expect(observador.pushes, <String>['/', 'p18']);

    await tester.tap(volver);
    await tester.pumpAndSettle();

    expect(find.text('origen-real'), findsOneWidget);
    expect(observador.pops, <String>['p18']);
    expect(observador.pushes, <String>['/', 'p18']);
  });

  testWidgets('el shell deja Perfil al final (sin Outfits)', (tester) async {
    final wardrobe = WardrobeViewModel(
      garmentService: FakeOutfitGarmentService([prendaDePrueba('a')]),
      uid: 'u-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: PrivateShell(
          wardrobe: const Text('armario'),
          profile: const Text('perfil'),
          wardrobeViewModel: wardrobe,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final destinos = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinos.map((destino) => destino.label).toList(), <String>[
      'Inicio',
      'Armario',
      'Historial',
      'Perfil',
    ]);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('perfil'), findsOneWidget);
    expect(find.text('armario'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
  });

  testWidgets(
    'muestra Escribiendo... mientras espera y luego la respuesta real',
    (tester) async {
      final vm = await _cargado();
      final chat = _ChatFalso();
      chat.pendiente = Completer<ChatRespuesta>();
      await tester.pumpWidget(_app(vm, chatService: chat));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('chat-entrada')),
        '¿Y para una cita?',
      );
      await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('chat-escribiendo')),
        findsOneWidget,
      );
      expect(find.text('Escribiendo...'), findsOneWidget);
      expect(find.text('¿Y para una cita?'), findsOneWidget);

      chat.pendiente!.complete(
        const ChatRespuesta(message: 'Prueba con tonos suaves.'),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('chat-escribiendo')),
        findsNothing,
      );
      expect(find.text('Prueba con tonos suaves.'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      final historial =
          prefs.getString(ChatMemoryService.claveHistorial('u-1')) ?? '';
      expect(historial, contains('¿Y para una cita?'));
      expect(historial, contains('Prueba con tonos suaves.'));
    },
  );

  testWidgets(
    'un error se muestra como aviso no persistido sin perder el mensaje',
    (tester) async {
      final vm = await _cargado();
      final chat = _ChatFalso(error: const ChatSinConexion());
      await tester.pumpWidget(_app(vm, chatService: chat));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('chat-entrada')),
        'Hola',
      );
      await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
      await tester.pumpAndSettle();

      expect(find.text('Hola'), findsOneWidget);
      expect(find.text(const ChatSinConexion().mensaje), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      final historial =
          prefs.getString(ChatMemoryService.claveHistorial('u-1')) ?? '';
      expect(historial, contains('Hola'));
      expect(historial, isNot(contains('No pudimos conectar')));
    },
  );

  testWidgets('restaura el historial vigente al abrir', (tester) async {
    final ahora = DateTime(2026, 12, 9, 12);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveHistorial('u-1'): jsonEncode(<Object?>[
        <String, Object?>{'role': 'user', 'content': 'Mensaje guardado'},
        <String, Object?>{'role': 'assistant', 'content': 'Respuesta guardada'},
      ]),
      ChatMemoryService.claveUltimaActualizacion('u-1'): ahora
          .subtract(const Duration(hours: 2))
          .toIso8601String(),
      ChatMemoryService.claveRetencion('u-1'): 1,
    });
    final vm = await _cargado();
    await tester.pumpWidget(
      _app(vm, chatMemory: ChatMemoryService(clock: () => ahora)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mensaje guardado'), findsOneWidget);
    expect(find.text('Respuesta guardada'), findsOneWidget);
    expect(find.text(_bienvenida), findsNothing);
  });

  testWidgets('restaura la tarjeta del outfit desde la memoria', (
    tester,
  ) async {
    final ahora = DateTime(2026, 12, 9, 12);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveHistorial('u-1'): jsonEncode(<Object?>[
        <String, Object?>{'role': 'user', 'content': '¿Qué me pongo?'},
        <String, Object?>{
          'role': 'assistant',
          'content': 'Te armé un look.',
          'outfit_data': <String, Object?>{
            'titulo': 'Casual',
            'prendas': <Object?>[
              <String, Object?>{'garmentId': 'a', 'rol': 'superior'},
            ],
          },
        },
      ]),
      ChatMemoryService.claveUltimaActualizacion('u-1'): ahora
          .subtract(const Duration(hours: 2))
          .toIso8601String(),
      ChatMemoryService.claveRetencion('u-1'): 1,
    });
    final vm = await _cargado();
    await tester.pumpWidget(
      _app(vm, chatMemory: ChatMemoryService(clock: () => ahora)),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('chat-outfit-tarjeta')),
      findsOneWidget,
    );
    expect(find.text('Propuesta · 1 prenda'), findsOneWidget);
  });

  testWidgets('el historial expirado se borra y vuelve la bienvenida inicial', (
    tester,
  ) async {
    final ahora = DateTime(2026, 12, 9, 12);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveHistorial('u-1'): jsonEncode(<Object?>[
        <String, Object?>{'role': 'user', 'content': 'Viejo mensaje'},
      ]),
      ChatMemoryService.claveUltimaActualizacion('u-1'): ahora
          .subtract(const Duration(hours: 25))
          .toIso8601String(),
      ChatMemoryService.claveRetencion('u-1'): 1,
    });
    final vm = await _cargado();
    await tester.pumpWidget(
      _app(vm, chatMemory: ChatMemoryService(clock: () => ahora)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Viejo mensaje'), findsNothing);
    expect(find.text(_bienvenida), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ChatMemoryService.claveHistorial('u-1')), isNull);
  });

  testWidgets('el engranaje abre la retención, guarda la elegida y avisa', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('chat-retencion')));
    await tester.pumpAndSettle();

    expect(find.text('Retención del historial'), findsOneWidget);
    for (final dias in <int>[1, 3, 7, 15, 30]) {
      expect(find.byKey(ValueKey<String>('retencion-$dias')), findsOneWidget);
    }

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('retencion-7')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('retencion-7')));
    await tester.pumpAndSettle();

    expect(find.text('Historial configurado para 7 días'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(ChatMemoryService.claveRetencion('u-1')), 7);
  });

  testWidgets('la retención de 1 día se anuncia en singular', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveRetencion('u-1'): 7,
    });
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('chat-retencion')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('retencion-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('retencion-1')));
    await tester.pumpAndSettle();

    expect(find.text('Historial configurado para 1 día'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(ChatMemoryService.claveRetencion('u-1')), 1);
  });

  testWidgets('el engranaje borra el historial con confirmación', (
    tester,
  ) async {
    final ahora = DateTime(2026, 12, 9, 12);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveHistorial('u-1'): jsonEncode(<Object?>[
        <String, Object?>{'role': 'user', 'content': 'Mensaje que se borrará'},
      ]),
      ChatMemoryService.claveUltimaActualizacion('u-1'): ahora
          .subtract(const Duration(hours: 1))
          .toIso8601String(),
      ChatMemoryService.claveRetencion('u-1'): 3,
    });
    final vm = await _cargado();
    await tester.pumpWidget(
      _app(vm, chatMemory: ChatMemoryService(clock: () => ahora)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mensaje que se borrará'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('chat-retencion')));
    await tester.pumpAndSettle();
    expect(find.text('Borrar historial'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('chat-borrar-historial')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-borrar-historial')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Borrar conversación'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-borrar-cancelar')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mensaje que se borrará'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('chat-retencion')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('chat-borrar-historial')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-borrar-historial')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('chat-borrar-confirmar')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mensaje que se borrará'), findsNothing);
    expect(find.text(_bienvenida), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ChatMemoryService.claveHistorial('u-1')), isNull);
    // La retención elegida se conserva.
    expect(prefs.getInt(ChatMemoryService.claveRetencion('u-1')), 3);
  });
}
