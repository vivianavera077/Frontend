import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_spacing.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/assistant/views/assistant_outfit_result_screen.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Textos del asistente conversacional de reglas (TASK-120).
///
/// Son la única fuente de respuestas: no hay modelo de lenguaje, ni una frase
/// única repetida para todas las situaciones. Cada respuesta combina la
/// elección tocada con el estado real del diálogo y del armario.
abstract final class AssistantReplies {
  static const String saludoInicial =
      '¡Hola! ¿Cómo estás? Soy tu asistente, ¿en qué puedo ayudarte?';
  static const String saludo = '¡Hola de nuevo! ¿En qué te ayudo hoy?';
  static const String consejo =
      'Un consejo rápido: elige una sola prenda protagonista y acompáñala con '
      'tonos neutros; así el conjunto se ve intencional y no cargado.';
  static const String respaldo =
      'No estoy segura de entenderte. Elige una de las opciones y seguimos.';
  static const String gracias =
      '¡De nada! Aquí estoy si quieres otro consejo o armar un outfit.';

  static const List<String> saludos = <String>[
    '¡Hola! Me alegra verte por aquí. ¿En qué te ayudo?',
    '¡Buenas! Cuéntame, ¿qué necesitas hoy?',
    saludo,
  ];
  static const List<String> despedidas = <String>[
    '¡Hasta luego! Que tengas un día precioso y vuelve cuando quieras.',
    'Me despido por hoy. ¡Nos vemos pronto y gracias por escribirme!',
  ];
  static const List<String> consejos = <String>[
    consejo,
    'Un truco sencillo: repite un color en dos piezas y deja el resto en '
        'neutros. El resultado se ve armado sin esfuerzo.',
    'Antes de elegir, piensa en la ocasión y en cómo quieres sentirte: '
        'confort, seguridad o un toque moreno. Después combinamos solo prendas '
        'reales de tu armario.',
  ];

  static const String consejoPlaya =
      'Para la playa, un traje de baño cómodo y protector solar son lo '
      'esencial; añade una prenda ligera para cubrirte del sol.';
  static const String consejoFormal =
      'Para una ocasión formal, conviene una silueta limpia: camisa o blusa '
      'bien planchada, pantalón o falda de corte clásico y calzado cerrado.';
  static const String consejoDeporte =
      'Para hacer deporte, mejor telas transpirables y calzado cómodo que ya '
      'tengas en tu armario.';
  static const String consejoDiario =
      'Para el día a día, una base cómoda y una pieza con color suelen ser '
      'la combinación más fácil de repetir.';
  static const String consejoFiesta =
      'Para una fiesta, una prenda protagonista y complementos sencillos '
      'dejan que el conjunto brille sin cargarlo.';
  static const String consejoGenericoOcasion =
      'Para esa ocasión conviene partir de una prenda base neutra y sumar un '
      'toque de color con lo que ya tienes.';

  static const String pregOcasion = '¿Para qué ocasión?';
  static const String pregClima = '¿Qué clima hay?';
  static const String pregAccesorios = '¿Incluir accesorios?';
  static const String pregCantidad = '¿Cuántos?';
  static const String pregFecha = '¿Para qué fecha?';
  static const String pregCartera = '¿Incluir cartera?';
  static const String pregMaquillaje = '¿Sugerencia de maquillaje?';
  static const String pregTipoMaquillaje = '¿Tus productos o general?';
  static const String pregCalzado = '¿Tipo de calzado?';
  static const String pregChaqueta = '¿Incluir chaqueta?';
  static const String listo =
      '¡Listo! Ya tengo lo necesario. Toca «Generar outfit» para ver tu '
      'propuesta con fotos reales de tu armario.';
  static const String guardado =
      'Tu outfit ha sido guardado con éxito. ¿Necesitas ayuda con algo más? '
      '¿Generar más outfits o es todo por hoy?';
  static const String reinicio =
      '¡Claro! Estoy lista para ayudarte otra vez. ¿En qué te ayudo hoy?';
  static const String sinProductosMaquillaje =
      'No tengo productos de maquillaje disponibles en este momento, así que '
      'no voy a inventarlos. Puedo darte una sugerencia general.';
  static const String sinUbicacion =
      'No pude obtener el clima con tu ubicación. Puedes elegirlo con las '
      'opciones de arriba y seguimos.';

  /// TASK-204: resultado real de armar otro outfit tras un rechazo.
  static const String otroOutfitListo = 'Te muestro un outfit nuevo.';
  static const String otroOutfitFallo =
      'No pude generar un outfit nuevo; inténtalo de nuevo.';
}

/// Paso actual del diálogo. En cada paso se hace una sola pregunta.
enum AssistantEtapa {
  conversacion,
  ocasion,
  clima,
  accesorios,
  cantidadAccesorios,
  fecha,
  cartera,
  maquillaje,
  tipoMaquillaje,
  calzado,
  chaqueta,
  listo,
}

/// Mensaje visible de la conversación; vive solo mientras la hoja está abierta.
@immutable
class AssistantChatMensaje {
  const AssistantChatMensaje({required this.texto, required this.esUsuario});

  final String texto;
  final bool esUsuario;
}

/// Fuente opcional de productos reales de M5. Sin inyección no se inventan.
typedef AssistantProductosMaquillaje = Future<List<MakeupProduct>> Function();

/// Selector de fecha inyectable: en la app abre `showDatePicker` en español;
/// las pruebas lo sustituyen sin depender de la localización del calendario.
typedef AssistantDatePicker = Future<DateTime?> Function(
  BuildContext context,
  DateTime inicial,
);

/// Hoja del asistente: saludo, opciones táctiles y diálogo guiado (TASK-120).
///
/// Cada elección se aplica al `OutfitGenerationViewModel` real, con el mismo
/// armario de la sesión. No hay campo de texto, LLM, historial ni
/// persistencia: el chat se mantiene en memoria mientras la hoja está abierta.
class AssistantChatSheet extends StatefulWidget {
  const AssistantChatSheet({
    super.key,
    required this.wardrobe,
    this.ancla,
    this.locationProvider,
    this.weatherFetcher,
    this.elegirFecha,
    this.cargarProductosMaquillaje,
    this.saveController,
  });

  final WardrobeViewModel wardrobe;

  /// RF-317: prenda que se conserva en todas las propuestas. La ficha de la
  /// prenda abre esta hoja con ella para generar outfits que no la cambien.
  final Garment? ancla;

  /// Inyectables para probar la sugerencia de clima sin pedir permisos reales.
  final LocationProvider? locationProvider;
  final WeatherFetcher? weatherFetcher;

  /// Calendario inyectable; por defecto `showDatePicker` en español.
  final AssistantDatePicker? elegirFecha;

  /// Productos propios reales de M5. Si falta o falla se informa con honestidad.
  final AssistantProductosMaquillaje? cargarProductosMaquillaje;

  /// Controlador de guardado inyectable; por defecto el real de la sesión.
  final OutfitSaveController? saveController;

  @override
  State<AssistantChatSheet> createState() => _AssistantChatSheetState();
}

class _AssistantChatSheetState extends State<AssistantChatSheet> {
  late OutfitGenerationViewModel _vm;
  final ScrollController _scroll = ScrollController();
  final TextEditingController _entrada = TextEditingController();
  final List<AssistantChatMensaje> _mensajes = <AssistantChatMensaje>[];

  AssistantEtapa _etapa = AssistantEtapa.conversacion;

  /// Modo recomendación: solo se pregunta la fecha y el agente propone el
  /// outfit sin exigir ocasión ni clima.
  bool _modoRecomendacion = false;
  bool _generando = false;
  bool _esperandoCierre = false;
  bool _cargandoProductos = false;
  int _turno = 0;

  @override
  void initState() {
    super.initState();
    _vm = _crearViewModel();
    _mensajes.add(
      const AssistantChatMensaje(
        texto: AssistantReplies.saludoInicial,
        esUsuario: false,
      ),
    );
  }

  /// Crea el ViewModel de la conversación. RF-317: la prenda ancla, si la
  /// ficha la envió, viaja al ViewModel y se conserva en todas las propuestas.
  OutfitGenerationViewModel _crearViewModel() {
    final vm = OutfitGenerationViewModel(
      uid: widget.wardrobe.uid,
      wardrobe: widget.wardrobe,
      locationProvider: widget.locationProvider,
      weatherFetcher: widget.weatherFetcher,
    );
    final ancla = widget.ancla;
    if (ancla != null) {
      vm.setAncla(ancla);
    }
    return vm;
  }

  @override
  void dispose() {
    _vm.dispose();
    _entrada.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // --- Reglas locales -----------------------------------------------------

  String _variar(List<String> opciones) => opciones[_turno % opciones.length];

  /// Ocasiones dichas con palabras de todos los días, resueltas a los IDs
  /// estables del catálogo. No se crea un ID nuevo ni se guarda texto libre.
  String? _ocasionDe(String etiqueta) => switch (etiqueta) {
    'playa' || 'diario' || 'deporte' => GenerationOptions.salidaCasual.id,
    'formal' => GenerationOptions.eventoFormal.id,
    'trabajo' => GenerationOptions.trabajo.id,
    'universidad' => GenerationOptions.universidad.id,
    'cita' => GenerationOptions.cita.id,
    'fiesta' => GenerationOptions.fiesta.id,
    _ => null,
  };

  String _consejoPara(String id) {
    if (id == GenerationOptions.salidaCasual.id) {
      return AssistantReplies.consejoDiario;
    }
    if (id == GenerationOptions.fiesta.id) {
      return AssistantReplies.consejoFiesta;
    }
    if (id == GenerationOptions.eventoFormal.id ||
        id == GenerationOptions.trabajo.id ||
        id == GenerationOptions.cita.id) {
      return AssistantReplies.consejoFormal;
    }
    return AssistantReplies.consejoGenericoOcasion;
  }

  /// «soleado» entra en el catálogo como día cálido: no se inventa un clima.
  String? _climaDe(String etiqueta) => switch (etiqueta) {
    'soleado' || 'calido' => GenerationOptions.calido.id,
    'templado' => GenerationOptions.templado.id,
    'frio' => GenerationOptions.frio.id,
    'lluvioso' => GenerationOptions.lluvioso.id,
    _ => null,
  };

  bool get _ocasionFormal =>
      _vm.ocasion == GenerationOptions.eventoFormal.id ||
      _vm.ocasion == GenerationOptions.trabajo.id ||
      _vm.ocasion == GenerationOptions.cita.id ||
      _vm.ocasion == GenerationOptions.fiesta.id;

  void _agregar(String texto, {required bool esUsuario}) {
    setState(() {
      _mensajes.add(AssistantChatMensaje(texto: texto, esUsuario: esUsuario));
      if (!esUsuario) {
        _turno++;
      }
    });
    _desplazarAlFinal();
  }

  void _agregarTurno(String etiqueta, String respuesta) {
    _agregar(etiqueta, esUsuario: true);
    _agregar(respuesta, esUsuario: false);
  }

  void _desplazarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) {
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: StyleMateTheme.motionStandard,
        curve: Curves.easeOut,
      );
    });
  }

  /// Punto de entrada de todas las opciones tocables.
  void _elegir(String valor, String etiqueta) {
    if (_esperandoCierre) {
      _elegirCierre(valor, etiqueta);
      return;
    }
    if (valor == 'consejo' && _etapa == AssistantEtapa.conversacion) {
      _agregarTurno(etiqueta, _variar(AssistantReplies.consejos));
      return;
    }
    if (valor == 'outfit' && _etapa == AssistantEtapa.conversacion) {
      // Modo recomendación: el agente propone outfits de todo el armario sin
      // exigir ocasión ni clima; solo pregunta la fecha para poder guardarlo.
      _agregarTurno(
        etiqueta,
        '¡Perfecto! ¿Para qué fecha es? La uso solo para guardar tu outfit.',
      );
      // El agente arma solo una propuesta completa: incluye accesorios y
      // cartera disponibles, y el clima se detecta al generar.
      _vm.setIncluirAccesorios(true);
      _vm.setIncluirCartera(true);
      setState(() {
        _modoRecomendacion = true;
        _etapa = AssistantEtapa.fecha;
      });
      return;
    }
    if (_etapa == AssistantEtapa.conversacion) {
      return;
    }
    // Desde la recomendación directa se puede refinar el contexto si la
    // usuaria quiere; el camino corto (solo fecha) sigue siendo el principal.
    if (valor == 'personalizar' &&
        (_etapa == AssistantEtapa.fecha || _etapa == AssistantEtapa.listo)) {
      _agregar(etiqueta, esUsuario: true);
      setState(() {
        _modoRecomendacion = false;
        _etapa = AssistantEtapa.ocasion;
      });
      _agregar(AssistantReplies.pregOcasion, esUsuario: false);
      return;
    }
    _agregar(etiqueta, esUsuario: true);
    switch (_etapa) {
      case AssistantEtapa.ocasion:
        _aplicarOcasion(valor);
      case AssistantEtapa.clima:
        _aplicarClima(valor);
      case AssistantEtapa.accesorios:
        _aplicarAccesorios(valor);
      case AssistantEtapa.cantidadAccesorios:
        _aplicarCantidad(valor);
      case AssistantEtapa.fecha:
        _aplicarFecha(valor);
      case AssistantEtapa.cartera:
        _aplicarCartera(valor);
      case AssistantEtapa.maquillaje:
        _aplicarMaquillaje(valor);
      case AssistantEtapa.tipoMaquillaje:
        _aplicarTipoMaquillaje(valor);
      case AssistantEtapa.calzado:
        _aplicarCalzado(valor, etiqueta);
      case AssistantEtapa.chaqueta:
        _aplicarChaqueta(valor);
      case AssistantEtapa.conversacion:
      case AssistantEtapa.listo:
        break;
    }
  }

  // --- Texto libre -------------------------------------------------------

  String _normalizar(String texto) {
    const conTilde = 'áéíóúüñ';
    const sinTilde = 'aeiouun';
    final buffer = StringBuffer();
    for (final rune in texto.toLowerCase().runes) {
      final caracter = String.fromCharCode(rune);
      final indice = conTilde.indexOf(caracter);
      buffer.write(indice >= 0 ? sinTilde[indice] : caracter);
    }
    return buffer.toString();
  }

  bool _contiene(String normalizado, List<String> claves) =>
      claves.any(normalizado.contains);

  // --- TASK-204: rechazo de la prenda propuesta --------------------------

  /// Expresiones de rechazo de la propuesta actual, ya normalizadas sin
  /// tildes y en minúsculas.
  static const List<String> _frasesRechazo = <String>[
    'ya no quiero',
    'no me gusta',
    'quita esa prenda',
    'quitala',
    'cambiala',
    'hazme otro outfit',
    'otro outfit',
  ];

  /// Palabras de prenda que puede nombrar un rechazo, resueltas al ID estable
  /// de la categoría del armario.
  static const Map<String, String> _categoriaPorPalabra = <String, String>{
    'chaqueta': 'chaquetas',
    'abrigo': 'chaquetas',
    'blazer': 'chaquetas',
    'cartera': 'carteras',
    'bolso': 'carteras',
    'accesorio': 'accesorios',
    'collar': 'accesorios',
    'aretes': 'accesorios',
    'pulsera': 'accesorios',
    'reloj': 'accesorios',
    'vincha': 'accesorios',
    'lazo': 'accesorios',
    'cadena': 'accesorios',
    'zapato': 'calzado',
    'calzado': 'calzado',
    'tenis': 'calzado',
    'sandalias': 'calzado',
    'blusa': 'blusas-tops',
    'camisa': 'blusas-tops',
    'pantalon': 'pantalones',
    'falda': 'faldas',
    'short': 'shorts',
    'vestido': 'vestidos',
  };

  bool _esRechazo(String normalizado) =>
      _contiene(normalizado, _frasesRechazo) ||
      (normalizado.contains('quita') &&
          _categoriaNombrada(normalizado) != null);

  String? _categoriaNombrada(String normalizado) {
    for (final entrada in _categoriaPorPalabra.entries) {
      if (normalizado.contains(entrada.key)) {
        return entrada.value;
      }
    }
    return null;
  }

  static String _categoriaDe(Garment prenda) =>
      prenda.categoria.trim().toLowerCase();

  /// Apaga la compuerta pública de una categoría que el motor incluye aparte.
  bool _excluirCategoria(String categoria) {
    switch (categoria) {
      case 'chaquetas':
        _vm.setIncluirChaqueta(false);
        return true;
      case 'carteras':
        _vm.setIncluirCartera(false);
        return true;
      case 'accesorios':
        _vm.setIncluirAccesorios(false);
        return true;
    }
    return false;
  }

  /// TASK-204: retira la prenda rechazada del contexto y lanza una propuesta
  /// nueva con el motor existente. La confirmación dice lo que realmente
  /// ocurrió: nunca «listo» si la generación no llegó a abrirse.
  Future<void> _rechazarYGenerar(String texto, String normalizado) async {
    _agregar(texto, esUsuario: true);
    final categoria = _categoriaNombrada(normalizado);
    final excluidas = <String>{};
    if (categoria != null) {
      for (final prenda in _vm.prendasElegibles) {
        if (_categoriaDe(prenda) == categoria) {
          excluidas.add(prenda.id);
        }
      }
    }
    final exclusionAplicada = categoria != null && _excluirCategoria(categoria);

    final ancla = _vm.ancla;
    final etiquetaAncla = _vm.etiquetaAncla;
    // El ancla sale del contexto cuando el rechazo es general o señala la
    // misma prenda que estaba fija.
    final retirarAncla =
        ancla != null &&
        (categoria == null ||
            _categoriaDe(ancla) == categoria ||
            excluidas.contains(ancla.id));
    if (retirarAncla) {
      _vm.limpiarAncla();
    }
    // Para armar otro outfit sin exigir ocasión ni clima se usa la
    // recomendación directa que el flujo ya prevé.
    setState(() {
      _esperandoCierre = false;
      if (!_vm.puedeContinuar) {
        _modoRecomendacion = true;
      }
    });

    final generado = await _generar(excluir: excluidas);
    if (!mounted) {
      return;
    }
    final confirmacion = <String>[];
    if (retirarAncla && (etiquetaAncla?.trim().isNotEmpty ?? false)) {
      confirmacion.add('Retiré «$etiquetaAncla» de tu propuesta.');
    }
    if (!retirarAncla) {
      if (excluidas.isNotEmpty) {
        confirmacion.add('Quité esa prenda de tu propuesta.');
      } else if (exclusionAplicada) {
        confirmacion.add('Ya no incluyo esa categoría en tu propuesta.');
      } else if (categoria != null) {
        confirmacion.add('No encontré esa prenda en tu armario.');
      }
    }
    confirmacion.add(
      generado
          ? AssistantReplies.otroOutfitListo
          : AssistantReplies.otroOutfitFallo,
    );
    _agregar(confirmacion.join(' '), esUsuario: false);
  }

  /// Texto escrito en la barra (o llegado desde el resultado): se traduce a
  /// una de las opciones del flujo y se reutiliza la misma lógica de toques.
  void _enviar(String texto) {
    final limpio = texto.trim();
    if (limpio.isEmpty) {
      return;
    }
    _entrada.clear();
    final n = _normalizar(limpio);

    // TASK-204: con una prenda ancla abierta, un rechazo la retira (o excluye
    // la prenda nombrada) y arma un outfit nuevo. Sin ancla se conserva el
    // flujo normal del mensaje.
    if (_vm.ancla != null && _esRechazo(n)) {
      unawaited(_rechazarYGenerar(limpio, n));
      return;
    }

    if (_esperandoCierre) {
      if (_contiene(n, const <String>[
        'todo por hoy',
        'es todo',
        'adios',
        'nos vemos',
        'hasta luego',
      ])) {
        _elegir('fin', limpio);
      } else if (_contiene(n, const <String>[
        'generar mas',
        'mas outfits',
        'otro outfit',
      ])) {
        _elegir('mas', limpio);
      } else {
        _agregarTurno(limpio, AssistantReplies.guardado);
      }
      return;
    }

    // Comando de texto (sin chip visible) para abrir el flujo detallado desde
    // la recomendación directa, si la usuaria lo pide escribiendo.
    if (_modoRecomendacion &&
        (_etapa == AssistantEtapa.fecha || _etapa == AssistantEtapa.listo) &&
        _contiene(n, const <String>['personalizar', 'opciones', 'detallado'])) {
      _agregarTurno(limpio, AssistantReplies.pregOcasion);
      setState(() {
        _modoRecomendacion = false;
        _etapa = AssistantEtapa.ocasion;
      });
      return;
    }

    if (_etapa == AssistantEtapa.conversacion) {
      if (_contiene(n, const <String>[
        'hola',
        'buenas',
        'hey',
        'buenos dias',
      ])) {
        _agregarTurno(limpio, _variar(AssistantReplies.saludos));
      } else if (_contiene(n, const <String>['consejo', 'estilo', 'tip'])) {
        _agregarTurno(limpio, _variar(AssistantReplies.consejos));
      } else if (_contiene(n, const <String>['gracias'])) {
        _agregarTurno(limpio, AssistantReplies.gracias);
      } else if (_contiene(n, const <String>[
        'adios',
        'nos vemos',
        'hasta luego',
      ])) {
        _agregarTurno(limpio, _variar(AssistantReplies.despedidas));
      } else if (_contiene(n, const <String>[
        'outfit',
        'conjunto',
        'vestir',
        'combinar',
        'look',
      ])) {
        _elegir('outfit', limpio);
      } else {
        _agregarTurno(limpio, AssistantReplies.respaldo);
      }
      return;
    }

    if (_etapa == AssistantEtapa.ocasion) {
      for (final valor in const <String>[
        'playa',
        'trabajo',
        'universidad',
        'cita',
        'diario',
        'deporte',
        'fiesta',
        'formal',
      ]) {
        if (n.contains(valor)) {
          _elegir(valor, limpio);
          return;
        }
      }
    } else if (_etapa == AssistantEtapa.clima) {
      if (_contiene(n, const <String>['no lo se', 'no se', 'no sabr'])) {
        _agregar(limpio, esUsuario: true);
        unawaited(_pedirClima(etiqueta: limpio));
        return;
      }
      for (final valor in const <String>[
        'soleado',
        'calido',
        'templado',
        'frio',
        'lluvioso',
      ]) {
        if (n.contains(valor)) {
          _elegir(valor, limpio);
          return;
        }
      }
    } else if (_etapa == AssistantEtapa.accesorios ||
        _etapa == AssistantEtapa.cartera ||
        _etapa == AssistantEtapa.maquillaje ||
        _etapa == AssistantEtapa.chaqueta) {
      if (_contiene(n, const <String>['si', 'sí', 'claro', 'por supuesto'])) {
        _elegir('si', limpio);
        return;
      }
      if (_contiene(n, const <String>['no', 'nunca', 'prefiero no'])) {
        _elegir('no', limpio);
        return;
      }
      if (_etapa == AssistantEtapa.chaqueta &&
          _contiene(n, const <String>['segun', 'clima', 'auto'])) {
        _elegir('auto', limpio);
        return;
      }
    } else if (_etapa == AssistantEtapa.cantidadAccesorios) {
      final numero = int.tryParse(limpio);
      if (numero != null) {
        _elegir('$numero', limpio);
        return;
      }
    } else if (_etapa == AssistantEtapa.fecha) {
      if (_contiene(n, const <String>['hoy'])) {
        _elegir('hoy', limpio);
        return;
      }
      _agregar(limpio, esUsuario: true);
      unawaited(_abrirCalendario());
      return;
    } else if (_etapa == AssistantEtapa.tipoMaquillaje) {
      if (_contiene(n, const <String>['mis productos', 'productos', 'mios'])) {
        _elegir('productos', limpio);
        return;
      }
      if (_contiene(n, const <String>['general', 'sugerencia'])) {
        _elegir('general', limpio);
        return;
      }
    } else if (_etapa == AssistantEtapa.calzado) {
      for (final opcion in TipoCalzadoOptions.opciones) {
        if (n.contains(_normalizar(opcion.etiqueta))) {
          _elegir(opcion.id, limpio);
          return;
        }
      }
    }
    _agregarTurno(limpio, AssistantReplies.respaldo);
  }

  void _avanzar(AssistantEtapa siguiente, String respuesta) {
    setState(() => _etapa = siguiente);
    _agregar(respuesta, esUsuario: false);
  }

  void _aplicarOcasion(String valor) {
    final id = _ocasionDe(valor);
    if (id == null) {
      _agregar(AssistantReplies.respaldo, esUsuario: false);
      return;
    }
    _vm.setOcasion(id);
    final etiqueta = GenerationOptions.etiquetaOcasion(id);
    // La playa y el deporte comparten ID canónico, pero merecen un consejo
    // distinto: se elige con la palabra que la usuaria tocó, no con el ID.
    final consejo = switch (valor) {
      'playa' => AssistantReplies.consejoPlaya,
      'deporte' => AssistantReplies.consejoDeporte,
      _ => _consejoPara(id),
    };
    _avanzar(
      AssistantEtapa.clima,
      '$consejo Anotado: $etiqueta. ${AssistantReplies.pregClima}',
    );
  }

  void _aplicarClima(String valor) {
    final id = _climaDe(valor);
    if (id == null) {
      _agregar(AssistantReplies.respaldo, esUsuario: false);
      return;
    }
    _vm.setClima(id);
    final etiqueta = GenerationOptions.etiquetaClima(id);
    _avanzar(
      AssistantEtapa.accesorios,
      'Con $etiqueta bajo el brazo, lo combinamos bien. '
      '${AssistantReplies.pregAccesorios}',
    );
  }

  void _aplicarAccesorios(String valor) {
    final quiere = valor == 'si';
    _vm.setIncluirAccesorios(quiere);
    if (!quiere) {
      _avanzar(
        AssistantEtapa.fecha,
        'Sin accesorios: dejamos el conjunto limpio. ${AssistantReplies.pregFecha}',
      );
      return;
    }
    _avanzar(
      AssistantEtapa.cantidadAccesorios,
      '¡Bien! Los accesorios dan personalidad. ${AssistantReplies.pregCantidad}',
    );
  }

  void _aplicarCantidad(String valor) {
    final cantidad = int.tryParse(valor);
    if (cantidad == null || cantidad < 1 || cantidad > 3) {
      _agregar(AssistantReplies.respaldo, esUsuario: false);
      return;
    }
    _vm.setIncluirAccesorios(true);
    _vm.setMaxAccesorios(cantidad);
    _avanzar(
      AssistantEtapa.fecha,
      'Hasta $cantidad accesorios, sin pasar de ahí. ${AssistantReplies.pregFecha}',
    );
  }

  void _aplicarFecha(String valor) {
    if (valor == 'sin') {
      _vm.setFecha(null);
      _avanzar(
        AssistantEtapa.listo,
        'Sin fecha. Toca «Generar outfit» y te muestro combinaciones de tu '
        'armario.',
      );
      return;
    }
    if (valor != 'hoy') {
      _agregar(AssistantReplies.respaldo, esUsuario: false);
      return;
    }
    final hoy = DateTime.now();
    _confirmarFecha(DateTime(hoy.year, hoy.month, hoy.day), 'para hoy');
  }

  /// Acción principal del paso: calendario nativo en español, inyectable en
  /// pruebas. Solo una fecha elegida por la usuaria llega al ViewModel.
  Future<void> _abrirCalendario() async {
    final inicial = _vm.fecha ?? DateTime.now();
    final inyectado = widget.elegirFecha;
    final DateTime? elegida;
    if (inyectado != null) {
      elegida = await inyectado(context, inicial);
    } else {
      elegida = await showDatePicker(
        context: context,
        initialDate: inicial,
        firstDate: DateTime(1900),
        lastDate: DateTime(2100),
        locale: const Locale('es'),
      );
    }
    if (!mounted || elegida == null) {
      return;
    }
    _confirmarFecha(elegida, _fechaVisible(elegida));
  }

  static String _fechaVisible(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    return '$dia/$mes/${fecha.year}';
  }

  void _confirmarFecha(DateTime fecha, String cuando) {
    _vm.setFecha(fecha);
    if (_modoRecomendacion) {
      _avanzar(
        AssistantEtapa.listo,
        'Listo, lo dejo agendado $cuando. Toca «Generar outfit» y te muestro '
        'combinaciones de tu armario.',
      );
      return;
    }
    _avanzar(
      AssistantEtapa.cartera,
      'Lo dejamos agendado $cuando. ${AssistantReplies.pregCartera}',
    );
  }

  void _aplicarCartera(String valor) {
    final quiere = valor == 'si';
    _vm.setIncluirCartera(quiere);
    _avanzar(
      AssistantEtapa.maquillaje,
      quiere
          ? 'Incluyo una cartera de tu armario. ${AssistantReplies.pregMaquillaje}'
          : 'Sin cartera por ahora. ${AssistantReplies.pregMaquillaje}',
    );
  }

  void _aplicarMaquillaje(String valor) {
    final quiere = valor == 'si';
    _vm.setIncluirMaquillaje(quiere);
    if (!quiere) {
      _vm.setUsarMaquillajePropio(false);
      _avanzar(
        AssistantEtapa.calzado,
        'Lo dejamos sin maquillaje; el outfit no depende de él. '
        '${AssistantReplies.pregCalzado}',
      );
      return;
    }
    _avanzar(
      AssistantEtapa.tipoMaquillaje,
      'Me encanta el toque final. ${AssistantReplies.pregTipoMaquillaje}',
    );
  }

  Future<void> _aplicarTipoMaquillaje(String valor) async {
    if (valor != 'productos') {
      _vm.setUsarMaquillajePropio(false);
      _avanzar(
        AssistantEtapa.calzado,
        'Te daré una sugerencia general, sin asumir qué productos tienes. '
        '${AssistantReplies.pregCalzado}',
      );
      return;
    }
    setState(() => _cargandoProductos = true);
    List<MakeupProduct> productos = const <MakeupProduct>[];
    try {
      final fuente = widget.cargarProductosMaquillaje;
      if (fuente != null) {
        productos = await fuente();
      }
    } catch (_) {
      productos = const <MakeupProduct>[];
    }
    if (!mounted) {
      return;
    }
    final propios = productos
        .where((producto) => producto.activa && producto.estaDisponible)
        .toList(growable: false);
    setState(() => _cargandoProductos = false);
    if (propios.isEmpty) {
      _vm.setUsarMaquillajePropio(false);
      _avanzar(
        AssistantEtapa.calzado,
        '${AssistantReplies.sinProductosMaquillaje} ${AssistantReplies.pregCalzado}',
      );
      return;
    }
    _vm.setUsarMaquillajePropio(true);
    final nombres = propios
        .take(3)
        .map((producto) => producto.nombre)
        .join(', ');
    _avanzar(
      AssistantEtapa.calzado,
      'Usaré tus productos reales: $nombres. ${AssistantReplies.pregCalzado}',
    );
  }

  void _aplicarCalzado(String valor, String etiqueta) {
    final id = valor == TipoCalzadoOptions.cualquieraId ? null : valor;
    if (id != null && !TipoCalzadoOptions.esValido(id)) {
      _agregar(AssistantReplies.respaldo, esUsuario: false);
      return;
    }
    final incompatible = _ocasionFormal && (id == 'tenis' || id == 'sandalias');
    if (incompatible) {
      final alternativa = _vm.ocasion == GenerationOptions.fiesta.id
          ? 'tacones'
          : 'mocasines';
      _agregar(
        '$etiqueta no encaja con esta ocasión: para un look más formal conviene '
        'calzado cerrado. Te recomiendo $alternativa, si lo tienes en tu '
        'armario. ${AssistantReplies.pregCalzado}',
        esUsuario: false,
      );
      return;
    }
    _vm.setTipoCalzado(valor);
    final elegido = TipoCalzadoOptions.etiqueta(
      valor == TipoCalzadoOptions.cualquieraId
          ? TipoCalzadoOptions.cualquieraId
          : valor,
    );
    _avanzar(
      AssistantEtapa.chaqueta,
      elegido.isEmpty
          ? 'Cualquier calzado válido de tu armario. ${AssistantReplies.pregChaqueta}'
          : '$elegido anotado. ${AssistantReplies.pregChaqueta}',
    );
  }

  void _aplicarChaqueta(String valor) {
    switch (valor) {
      case 'si':
        _vm.setIncluirChaqueta(true);
      case 'no':
        _vm.setIncluirChaqueta(false);
      default:
        _vm.setIncluirChaqueta(null);
    }
    setState(() {
      _etapa = AssistantEtapa.listo;
    });
    _agregar(AssistantReplies.listo, esUsuario: false);
  }

  // --- Clima por ubicación y cierre --------------------------------------

  Future<void> _pedirClima({String etiqueta = 'Usar mi ubicación'}) async {
    await _vm.sugerirClimaPorUbicacion();
    if (!mounted) {
      return;
    }
    if (_vm.puedeConfirmarSugerencia) {
      _vm.confirmarSugerencia();
      final etiquetaClima = GenerationOptions.etiquetaClima(_vm.clima ?? '');
      _agregarTurno(
        etiqueta,
        'El clima en tu zona es $etiquetaClima. '
        '${AssistantReplies.pregAccesorios}',
      );
      setState(() => _etapa = AssistantEtapa.accesorios);
      return;
    }
    _agregarTurno(etiqueta, AssistantReplies.sinUbicacion);
  }

  void _elegirCierre(String valor, String etiqueta) {
    _agregar(etiqueta, esUsuario: true);
    if (valor == 'fin') {
      _agregar(_variar(AssistantReplies.despedidas), esUsuario: false);
      setState(() {
        _esperandoCierre = false;
        _etapa = AssistantEtapa.conversacion;
      });
      return;
    }
    _reiniciarFlujo();
  }

  void _reiniciarFlujo() {
    _vm.dispose();
    _vm = _crearViewModel();
    setState(() {
      _mensajes.clear();
      _esperandoCierre = false;
      _etapa = AssistantEtapa.conversacion;
      _generando = false;
      _modoRecomendacion = false;
    });
    _agregar(AssistantReplies.reinicio, esUsuario: false);
  }

  /// En modo recomendación no se exige ocasión ni clima: el motor propone
  /// combinaciones válidas de todo el armario disponible.
  bool get _puedeGenerar => _vm.puedeContinuar || _modoRecomendacion;

  /// Genera con el inventario vigente y vuelve al chat al guardar.
  ///
  /// Devuelve `true` si la pantalla de resultado llegó a abrirse. TASK-204:
  /// [excluir] retira IDs concretos de la instantánea enviada al motor sin
  /// tocar el ViewModel, que no expone una exclusión por prenda.
  Future<bool> _generar({Set<String> excluir = const <String>{}}) async {
    if (_generando || !_puedeGenerar) {
      return false;
    }
    _generando = true;
    // En modo recomendación el clima se detecta automáticamente (pide permiso
    // la primera vez). Si no se concede, se genera igual sin clima.
    if (_modoRecomendacion && _vm.clima == null) {
      await _vm.sugerirClimaPorUbicacion();
      if (_vm.puedeConfirmarSugerencia) {
        _vm.confirmarSugerencia();
      }
    }
    await _vm.sincronizarInventario();
    if (_vm.prendasElegibles.isEmpty) {
      await widget.wardrobe.load();
      await _vm.sincronizarInventario();
    }
    if (!mounted) {
      _generando = false;
      return false;
    }
    final contexto = _contextoSin(excluir);
    final navegacion = Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AssistantOutfitResultScreen(
          contexto: contexto,
          saveController: widget.saveController,
          alGuardarConExito: () => Navigator.of(context).pop(true),
        ),
      ),
    );
    unawaited(_esperarCierre(navegacion));
    return true;
  }

  /// Restaura el estado del chat al cerrarse la pantalla de resultado, igual
  /// que antes de TASK-204, sin bloquear a quien lanzó la generación.
  Future<void> _esperarCierre(Future<bool?> navegacion) async {
    final guardado = await navegacion;
    if (!mounted) {
      _generando = false;
      return;
    }
    _generando = false;
    if (guardado == true) {
      setState(() {
        _esperandoCierre = true;
        _etapa = AssistantEtapa.conversacion;
      });
      _agregar(AssistantReplies.guardado, esUsuario: false);
    }
  }

  /// Copia de la instantánea sin las prendas indicadas; el resto del contexto
  /// (fecha, ocasión, clima, compuertas) se conserva tal cual.
  OutfitContext _contextoSin(Set<String> excluir) {
    final contexto = _vm.contexto;
    if (excluir.isEmpty) {
      return contexto;
    }
    bool conservar(Garment prenda) => !excluir.contains(prenda.id);
    return OutfitContext(
      uid: contexto.uid,
      fecha: contexto.fecha,
      ocasion: contexto.ocasion,
      clima: contexto.clima,
      prendasElegibles: contexto.prendasElegibles.where(conservar).toList(),
      anclaId: excluir.contains(contexto.anclaId) ? null : contexto.anclaId,
      incluirAccesorios: contexto.incluirAccesorios,
      incluirCartera: contexto.incluirCartera,
      tipoCartera: contexto.tipoCartera,
      tipoCalzado: contexto.tipoCalzado,
      accesoriosElegibles: contexto.accesoriosElegibles
          .where(conservar)
          .toList(),
      carterasElegibles: contexto.carterasElegibles.where(conservar).toList(),
      maxAccesorios: contexto.maxAccesorios,
      incluirChaqueta: contexto.incluirChaqueta,
      ocasiones: contexto.ocasiones,
      estilos: contexto.estilos,
      patron: contexto.patron,
      incluirMaquillaje: contexto.incluirMaquillaje,
      usarMaquillajePropio: contexto.usarMaquillajePropio,
    );
  }

  // --- Interfaz ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final disponible = media.size.height - media.viewInsets.bottom;
    final altura = (disponible * 0.85).clamp(280.0, media.size.height);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: altura,
        child: Column(
          children: <Widget>[
            _cabecera(),
            const Divider(height: 1),
            Expanded(child: _listaMensajes()),
            _barraMensajeria(),
          ],
        ),
      ),
    );
  }

  Widget _cabecera() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: <Widget>[
          _avatarAsistente(tamano: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Asistente de estilo',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey<String>('asistente-cerrar'),
            tooltip: 'Cerrar asistente',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _listaMensajes() {
    return ListView.builder(
      key: const ValueKey<String>('asistente-mensajes'),
      controller: _scroll,
      padding: const EdgeInsets.all(StyleMateSpacing.lg),
      itemCount: _mensajes.length + 1,
      itemBuilder: (context, index) {
        if (index >= _mensajes.length) {
          return _opcionesActuales();
        }
        return _burbujaMensaje(_mensajes[index]);
      },
    );
  }

  Widget _avatarAsistente({double tamano = 32}) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: StyleMateColors.oldMoneyCream,
        shape: BoxShape.circle,
        border: Border.all(
          color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.5),
        ),
      ),
      child: Icon(
        Icons.auto_awesome,
        size: tamano * 0.55,
        color: StyleMateColors.oldMoneyGold,
      ),
    );
  }

  Widget _burbujaMensaje(AssistantChatMensaje mensaje) {
    final esUsuario = mensaje.esUsuario;
    return Semantics(
      container: true,
      label: '${esUsuario ? 'Tú' : 'Asistente'}: ${mensaje.texto}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: StyleMateSpacing.md),
        child: Row(
          mainAxisAlignment: esUsuario
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            if (!esUsuario) ...<Widget>[
              _avatarAsistente(),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: esUsuario
                      ? StyleMateColors.smLavender
                      : StyleMateTheme.complementary,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(esUsuario ? 16 : 4),
                    bottomRight: Radius.circular(esUsuario ? 4 : 16),
                  ),
                  border: Border.all(
                    color: esUsuario
                        ? StyleMateColors.actionPrimary.withValues(alpha: 0.45)
                        : StyleMateTheme.cardBorder,
                  ),
                ),
                child: Text(
                  mensaje.texto,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opciones tocables de la pregunta actual. Nunca se escribe la respuesta.
  Widget _opcionesActuales() {
    if (_cargandoProductos) {
      return Semantics(
        liveRegion: true,
        child: const Padding(
          padding: EdgeInsets.all(StyleMateSpacing.md),
          child: Text(
            'Buscando tus productos de maquillaje…',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
        ),
      );
    }
    if (_esperandoCierre) {
      return _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-accion-mas',
          etiqueta: 'Generar más outfits',
          alElegir: () => _elegir('mas', 'Generar más outfits'),
        ),
        _chip(
          clave: 'asistente-accion-fin',
          etiqueta: 'Es todo por hoy',
          alElegir: () => _elegir('fin', 'Es todo por hoy'),
        ),
      ]);
    }
    return switch (_etapa) {
      AssistantEtapa.conversacion => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-accion-consejo',
          etiqueta: 'Dame un consejo',
          alElegir: () => _elegir('consejo', 'Dame un consejo'),
        ),
        _chip(
          clave: 'asistente-accion-outfit',
          etiqueta: 'Generar outfit',
          alElegir: () => _elegir('outfit', 'Generar outfit'),
        ),
      ]),
      AssistantEtapa.listo => Padding(
        padding: const EdgeInsets.only(top: StyleMateSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            StyleMateButton(
              key: const ValueKey<String>('asistente-generar'),
              label: 'Generar outfit',
              icon: Icons.auto_awesome,
              expand: true,
              onPressed: _generar,
            ),
          ],
        ),
      ),
      AssistantEtapa.ocasion => _filaOpciones(<Widget>[
        for (final valor in const <String>[
          'playa',
          'trabajo',
          'universidad',
          'cita',
          'diario',
          'deporte',
          'fiesta',
          'formal',
        ])
          _chip(
            clave: 'asistente-ocasion-$valor',
            etiqueta: _etiquetaOcasion(valor),
            alElegir: () => _elegir(valor, _etiquetaOcasion(valor)),
          ),
      ]),
      AssistantEtapa.clima => _filaOpciones(<Widget>[
        for (final valor in const <String>[
          'soleado',
          'calido',
          'templado',
          'frio',
          'lluvioso',
        ])
          _chip(
            clave: 'asistente-clima-$valor',
            etiqueta: _etiquetaClima(valor),
            alElegir: () => _elegir(valor, _etiquetaClima(valor)),
          ),
        Semantics(
          button: true,
          label: 'No sé el clima: usar mi ubicación',
          child: SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              key: const ValueKey<String>('asistente-usar-ubicacion'),
              tooltip: 'Usar mi ubicación',
              onPressed: _pedirClima,
              icon: const Icon(Icons.location_on_outlined),
            ),
          ),
        ),
      ]),
      AssistantEtapa.accesorios => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-accesorios-si',
          etiqueta: 'Sí',
          alElegir: () => _elegir('si', 'Sí'),
        ),
        _chip(
          clave: 'asistente-accesorios-no',
          etiqueta: 'No',
          alElegir: () => _elegir('no', 'No'),
        ),
      ]),
      AssistantEtapa.cantidadAccesorios => _filaOpciones(<Widget>[
        for (final valor in const <String>['1', '2', '3'])
          _chip(
            clave: 'asistente-accesorios-$valor',
            etiqueta: valor,
            alElegir: () => _elegir(valor, valor),
          ),
      ]),
      AssistantEtapa.fecha => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // «Hoy» y «Sin fecha» con el mismo diseño del calendario: cada uno
            // ocupa la mitad del ancho del botón de abajo.
            Row(
              children: <Widget>[
                Expanded(
                  child: _botonFecha(
                    clave: 'asistente-fecha-hoy',
                    icono: Icons.today_outlined,
                    etiqueta: 'Hoy',
                    onPressed: () => _elegir('hoy', 'Hoy'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _botonFecha(
                    clave: 'asistente-fecha-sin',
                    icono: Icons.event_busy_outlined,
                    etiqueta: 'Sin fecha',
                    onPressed: () => _elegir('sin', 'Sin fecha'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              button: true,
              label: 'Elegir fecha en el calendario',
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('asistente-fecha-calendario'),
                  style: _estiloBotonFecha,
                  onPressed: _abrirCalendario,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    _vm.fecha == null
                        ? 'Elegir fecha'
                        : 'Fecha: ${_fechaVisible(_vm.fecha!)}',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      AssistantEtapa.cartera => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-cartera-si',
          etiqueta: 'Sí',
          alElegir: () => _elegir('si', 'Sí'),
        ),
        _chip(
          clave: 'asistente-cartera-no',
          etiqueta: 'No',
          alElegir: () => _elegir('no', 'No'),
        ),
      ]),
      AssistantEtapa.maquillaje => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-maquillaje-no',
          etiqueta: 'No',
          alElegir: () => _elegir('no', 'No'),
        ),
        _chip(
          clave: 'asistente-maquillaje-si',
          etiqueta: 'Sí',
          alElegir: () => _elegir('si', 'Sí'),
        ),
      ]),
      AssistantEtapa.tipoMaquillaje => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-maquillaje-productos',
          etiqueta: 'Mis productos',
          alElegir: () => _elegir('productos', 'Mis productos'),
        ),
        _chip(
          clave: 'asistente-maquillaje-general',
          etiqueta: 'General',
          alElegir: () => _elegir('general', 'General'),
        ),
      ]),
      AssistantEtapa.calzado => _filaOpciones(<Widget>[
        for (final opcion in TipoCalzadoOptions.opciones)
          _chip(
            clave: 'asistente-calzado-${opcion.id}',
            etiqueta: opcion.etiqueta,
            alElegir: () => _elegir(opcion.id, opcion.etiqueta),
          ),
      ]),
      AssistantEtapa.chaqueta => _filaOpciones(<Widget>[
        _chip(
          clave: 'asistente-chaqueta-si',
          etiqueta: 'Sí',
          alElegir: () => _elegir('si', 'Sí'),
        ),
        _chip(
          clave: 'asistente-chaqueta-no',
          etiqueta: 'No',
          alElegir: () => _elegir('no', 'No'),
        ),
        _chip(
          clave: 'asistente-chaqueta-auto',
          etiqueta: 'Según clima',
          alElegir: () => _elegir('auto', 'Según clima'),
        ),
      ]),
    };
  }

  Widget _filaOpciones(List<Widget> children) => Semantics(
    container: true,
    label: 'Opciones del asistente',
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    ),
  );

  String _etiquetaOcasion(String valor) => switch (valor) {
    'playa' => 'Playa',
    'formal' => 'Formal',
    'diario' => 'Diario',
    'deporte' => 'Deporte',
    _ =>
      GenerationOptions.etiquetaOcasion(valor).isEmpty
          ? valor
          : GenerationOptions.etiquetaOcasion(valor),
  };

  String _etiquetaClima(String valor) => switch (valor) {
    'soleado' => 'Soleado',
    'calido' => 'Cálido',
    'frio' => 'Frío',
    _ => GenerationOptions.etiquetaClima(valor),
  };

  /// Barra de mensajería: también se puede escribir en vez de tocar opciones.
  Widget _barraMensajeria() {
    return Semantics(
      container: true,
      label: 'Escribir un mensaje al asistente',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 48,
                child: TextField(
                  key: const ValueKey<String>('asistente-entrada'),
                  controller: _entrada,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _enviar,
                  style: const TextStyle(
                    fontSize: 14,
                    color: StyleMateTheme.contrast,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Escribe un mensaje…',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton.filled(
                key: const ValueKey<String>('asistente-enviar'),
                tooltip: 'Enviar mensaje',
                style: IconButton.styleFrom(
                  backgroundColor: StyleMateColors.actionPrimary,
                  foregroundColor: StyleMateTheme.contrast,
                ),
                onPressed: () => _enviar(_entrada.text),
                icon: const Icon(Icons.send_outlined, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Estilo compartido por «Hoy», «Sin fecha» y «Elegir fecha».
  static final ButtonStyle _estiloBotonFecha = OutlinedButton.styleFrom(
    foregroundColor: StyleMateTheme.contrast,
    side: const BorderSide(color: StyleMateTheme.cardBorder),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
    ),
  );

  Widget _botonFecha({
    required String clave,
    required IconData icono,
    required String etiqueta,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        key: ValueKey<String>(clave),
        style: _estiloBotonFecha,
        onPressed: onPressed,
        icon: Icon(icono, size: 18),
        label: Text(etiqueta),
      ),
    );
  }

  /// Chip de catálogo con área táctil amplia y semántica en español.
  Widget _chip({
    required String clave,
    required String etiqueta,
    required VoidCallback alElegir,
  }) {
    return StyleMateCatalogChip(
      value: clave,
      label: etiqueta,
      semanticsLabel: etiqueta,
      selected: false,
      onSelected: (_) => alElegir(),
    );
  }
}
