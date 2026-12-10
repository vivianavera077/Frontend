import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/features/outfit/data/chat_memory_service.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ahora = DateTime(2026, 12, 9, 12);
  const uid = 'u-1';

  ChatMemoryService memoria({DateTime? reloj}) =>
      ChatMemoryService(clock: () => reloj ?? ahora);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> sembrarHistorial({
    required Duration antiguedad,
    int? retencion,
    String? historial,
    bool conFecha = true,
  }) async {
    final valores = <String, Object>{
      ChatMemoryService.claveHistorial(uid):
          historial ??
          jsonEncode(<Object?>[
            <String, Object?>{'role': 'user', 'content': 'hola'},
            <String, Object?>{'role': 'assistant', 'content': '¿qué tal?'},
          ]),
    };
    if (conFecha) {
      valores[ChatMemoryService.claveUltimaActualizacion(uid)] = ahora
          .subtract(antiguedad)
          .toIso8601String();
    }
    if (retencion != null) {
      valores[ChatMemoryService.claveRetencion(uid)] = retencion;
    }
    SharedPreferences.setMockInitialValues(valores);
  }

  test('retención por defecto 1 y valores inválidos vuelven a 1', () async {
    expect(await memoria().leerRetencion(uid), 1);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ChatMemoryService.claveRetencion(uid): 9,
    });
    expect(await memoria().leerRetencion(uid), 1);
  });

  test('guarda y carga el historial actualizando la fecha', () async {
    final servicio = memoria();
    await servicio.guardar(uid, <ChatMensaje>[
      const ChatMensaje.usuaria('hola'),
      const ChatMensaje.asistente('¿qué tal?'),
    ]);

    final cargados = await servicio.cargar(uid);
    expect(cargados.map((m) => m.content), <String>['hola', '¿qué tal?']);
    expect(cargados.first.esUsuaria, isTrue);
    expect(cargados.last.esUsuaria, isFalse);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(ChatMemoryService.claveUltimaActualizacion(uid)),
      ahora.toIso8601String(),
    );
  });

  test('con retención 1 expira a las 24 h y no antes', () async {
    await sembrarHistorial(antiguedad: const Duration(hours: 23, minutes: 59));
    expect(await memoria().cargar(uid), hasLength(2));

    await sembrarHistorial(antiguedad: const Duration(hours: 24));
    expect(await memoria().cargar(uid), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ChatMemoryService.claveHistorial(uid)), isNull);
    expect(
      prefs.getString(ChatMemoryService.claveUltimaActualizacion(uid)),
      isNull,
    );

    await sembrarHistorial(antiguedad: const Duration(hours: 24, seconds: 1));
    expect(await memoria().cargar(uid), isEmpty);
  });

  test('opciones 3, 7, 15 y 30 respetan su límite', () async {
    for (final dias in <int>[3, 7, 15, 30]) {
      await sembrarHistorial(
        antiguedad: Duration(days: dias) - const Duration(minutes: 1),
        retencion: dias,
      );
      expect(await memoria().cargar(uid), hasLength(2), reason: 'día $dias');

      await sembrarHistorial(
        antiguedad: Duration(days: dias),
        retencion: dias,
      );
      expect(await memoria().cargar(uid), isEmpty, reason: 'día $dias');
    }
  });

  test('historial sin fecha se considera expirado y se borra', () async {
    await sembrarHistorial(antiguedad: Duration.zero, conFecha: false);
    expect(await memoria().cargar(uid), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ChatMemoryService.claveHistorial(uid)), isNull);
  });

  test('JSON corrupto se limpia sin romper', () async {
    for (final crudo in <String>[
      'no es json',
      '{"role":"user"}',
      jsonEncode(<Object?>[
        <String, Object?>{'role': 'system', 'content': 'x'},
      ]),
      jsonEncode(<Object?>[
        <String, Object?>{'role': 'user', 'content': '   '},
      ]),
    ]) {
      await sembrarHistorial(antiguedad: Duration.zero, historial: crudo);
      expect(await memoria().cargar(uid), isEmpty, reason: crudo);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(ChatMemoryService.claveHistorial(uid)),
        isNull,
        reason: crudo,
      );
    }
  });

  test(
    'los registros inválidos se descartan y los válidos se conservan',
    () async {
      await sembrarHistorial(
        antiguedad: Duration.zero,
        historial: jsonEncode(<Object?>[
          <String, Object?>{'role': 'user', 'content': 'hola'},
          <String, Object?>{'role': 'system', 'content': 'x'},
          <String, Object?>{'role': 'assistant', 'content': 'buenas'},
        ]),
      );
      final cargados = await memoria().cargar(uid);
      expect(cargados.map((m) => m.content), <String>['hola', 'buenas']);
    },
  );

  test('conserva como máximo los últimos 100 mensajes', () async {
    final servicio = memoria();
    await servicio.guardar(uid, <ChatMensaje>[
      for (var i = 0; i < 120; i++) ChatMensaje.usuaria('m$i'),
    ]);

    final prefs = await SharedPreferences.getInstance();
    final crudos = jsonDecode(
      prefs.getString(ChatMemoryService.claveHistorial(uid))!,
    ) as List<dynamic>;
    expect(crudos, hasLength(100));
    expect((crudos.first as Map<String, dynamic>)['content'], 'm20');
    expect((crudos.last as Map<String, dynamic>)['content'], 'm119');
  });

  test('cada uid tiene su propio historial y su propia retención', () async {
    final servicio = memoria();
    await servicio.guardar('u-1', <ChatMensaje>[
      const ChatMensaje.usuaria('de u-1'),
    ]);
    await servicio.guardarRetencion('u-1', 7);

    expect(await servicio.cargar('u-2'), isEmpty);
    expect(await servicio.leerRetencion('u-2'), 1);
    expect(await servicio.leerRetencion('u-1'), 7);
    expect((await servicio.cargar('u-1')).single.content, 'de u-1');
  });

  test('solo acepta retenciones del conjunto permitido', () async {
    final servicio = memoria();
    expect(await servicio.guardarRetencion(uid, 4), isFalse);
    expect(await servicio.leerRetencion(uid), 1);
    for (final dias in <int>[1, 3, 7, 15, 30]) {
      expect(await servicio.guardarRetencion(uid, dias), isTrue);
      expect(await servicio.leerRetencion(uid), dias);
    }
  });

  test('la expiración borra el historial pero conserva la retención', () async {
    await sembrarHistorial(antiguedad: const Duration(days: 4), retencion: 3);
    expect(await memoria().cargar(uid), isEmpty);
    expect(await memoria().leerRetencion(uid), 3);
  });

  test('un uid vacío no toca el almacenamiento', () async {
    final servicio = memoria();
    await servicio.guardar('', <ChatMensaje>[const ChatMensaje.usuaria('x')]);
    expect(await servicio.cargar(''), isEmpty);
    expect(await servicio.leerRetencion(''), 1);
  });

  const outfit = OutfitData(
    titulo: 'Casual',
    explicacion: 'Tonos neutros.',
    prendas: <OutfitDataPrenda>[
      OutfitDataPrenda(garmentId: 'g-1', rol: 'superior'),
      OutfitDataPrenda(garmentId: 'g-2', rol: 'inferior'),
    ],
  );

  test('guarda y restaura el outfit de un mensaje del asistente', () async {
    final servicio = memoria();
    await servicio.guardar(uid, <ChatMensaje>[
      const ChatMensaje.usuaria('¿Qué me pongo?'),
      const ChatMensaje.asistente('Te armé un look.', outfitData: outfit),
    ]);

    final cargados = await servicio.cargar(uid);
    expect(cargados, hasLength(2));
    expect(cargados.last.outfitData?.titulo, 'Casual');
    expect(
      cargados.last.outfitData?.prendas.map((prenda) => prenda.garmentId),
      <String>['g-1', 'g-2'],
    );
    // El formato que viaja a la API sigue siendo solo role/content.
    expect(cargados.last.toJson().keys.toSet(), <String>{'role', 'content'});
  });

  test('un historial anterior sin outfit_data sigue cargando', () async {
    await sembrarHistorial(antiguedad: Duration.zero);
    final cargados = await memoria().cargar(uid);
    expect(cargados.map((mensaje) => mensaje.content), <String>[
      'hola',
      '¿qué tal?',
    ]);
    expect(cargados.every((mensaje) => mensaje.outfitData == null), isTrue);
  });

  test('un outfit_data inválido no descarta el mensaje', () async {
    await sembrarHistorial(
      antiguedad: Duration.zero,
      historial: jsonEncode(<Object?>[
        <String, Object?>{
          'role': 'assistant',
          'content': 'Respuesta válida',
          'outfit_data': 'raro',
        },
        <String, Object?>{
          'role': 'assistant',
          'content': 'Otra respuesta',
          'outfit_data': <String, Object?>{'prendas': 'no es lista'},
        },
      ]),
    );
    final cargados = await memoria().cargar(uid);
    expect(cargados.map((mensaje) => mensaje.content), <String>[
      'Respuesta válida',
      'Otra respuesta',
    ]);
    expect(cargados.every((mensaje) => mensaje.outfitData == null), isTrue);
  });
}
