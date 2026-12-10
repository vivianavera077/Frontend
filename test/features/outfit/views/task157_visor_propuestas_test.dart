// TASK-198: el chip «Generar outfit» se retiró del chat por contrato, así que
// el visor de propuestas ya no tiene entrada desde esta pantalla. Se conserva
// una comprobación útil del chat: el envío de texto sigue su flujo real.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

/// Chat sin red: responde al instante y registra lo enviado.
class _ChatFalso implements ChatPort {
  final List<List<ChatMensaje>> llamadas = <List<ChatMensaje>>[];

  @override
  Future<ChatRespuesta> responder(List<ChatMensaje> mensajes) {
    llamadas.add(List<ChatMensaje>.of(mensajes));
    return Future<ChatRespuesta>.value(
      const ChatRespuesta(message: 'Respuesta del asistente'),
    );
  }
}

Future<OutfitGenerationViewModel> _vm() async {
  final prendas = <Garment>[
    prendaMotor('top-1', categoria: 'blusas-tops'),
    prendaMotor('pantalon-1', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
  ];
  final wardrobe = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await wardrobe.load();
  final vm = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'la entrada del visor se retiró y el chat de texto sigue funcionando',
    (tester) async {
      final vm = await _vm();
      final chat = _ChatFalso();
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GenerateOutfitScreen(viewModel: vm, chatService: chat),
        ),
      );
      await tester.pumpAndSettle();

      // TASK-198: el chip «Generar outfit» ya no existe y no se abre el visor.
      expect(
        find.byKey(const ValueKey<String>('generar-outfit-chat')),
        findsNothing,
      );
      expect(find.text('Generar outfit'), findsNothing);
      expect(find.textContaining('Opción 1 de 5'), findsNothing);

      // El envío de texto conserva el flujo real del chat.
      await tester.enterText(
        find.byKey(const ValueKey<String>('chat-entrada')),
        'Quiero un look casual',
      );
      await tester.tap(find.byKey(const ValueKey<String>('chat-enviar')));
      await tester.pumpAndSettle();

      expect(chat.llamadas, hasLength(1));
      expect(chat.llamadas.single.last.content, 'Quiero un look casual');
      expect(chat.llamadas.single.last.role, 'user');
      expect(find.text('Quiero un look casual'), findsOneWidget);
      expect(find.text('Respuesta del asistente'), findsOneWidget);
    },
  );
}
