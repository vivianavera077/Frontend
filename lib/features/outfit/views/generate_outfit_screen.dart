// TASK-162: P13 se rediseña como chat «Asistente de estilo».
// TASK-175: cabecera premium, tarjeta de outfit dinámica y chips rápidos.
// TASK-179: rediseño Old Money de cabecera, tarjeta, calendario y barra.
// TASK-198: sin chips rápidos; fecha reconocida del mensaje y «Cambiar» pide
// otro look real al chat.
// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_outfit_flatlay.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/data/chat_memory_service.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show mensajeAnclaNoDisponible;
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/widgets/asistente_estilo_chat.dart';
import 'package:stylemate/features/outfit/widgets/chat_outfit_card.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// Café oscuro de la referencia: cabecera del calendario y burbuja de usuaria.
const Color _cafeOscuro = Color(0xFF3E2723);

/// P13/P18 — «Asistente de estilo»: chat para generar outfits.
///
/// Prepara fecha/clima y conserva el contexto en memoria. La generación con IA
/// y las cinco propuestas viven en [OutfitGenerationViewModel]; el respaldo
/// local sigue siendo la pantalla de resultados de siempre.
class GenerateOutfitScreen extends StatefulWidget {
  const GenerateOutfitScreen({
    super.key,
    required this.viewModel,
    this.onVerEstadoPrenda,
    this.chatService,
    this.chatMemory,
    this.reloj = DateTime.now,
  });

  final OutfitGenerationViewModel viewModel;

  /// RF-318: acción «Ver estado de la prenda». Inyectable para pruebas; por
  /// defecto vuelve a P15 con la ficha y su selector de disponibilidad.
  final VoidCallback? onVerEstadoPrenda;

  /// Puerto del chat inyectable; por defecto [ChatService] con la sesión real.
  final ChatPort? chatService;

  /// Memoria local inyectable; por defecto [ChatMemoryService].
  final ChatMemoryService? chatMemory;

  /// Reloj inyectable para reconocer «hoy» y «mañana» de forma determinista en
  /// las pruebas; en producción es [DateTime.now].
  final DateTime Function() reloj;

  @override
  State<GenerateOutfitScreen> createState() => _GenerateOutfitScreenState();
}

class _GenerateOutfitScreenState extends State<GenerateOutfitScreen> {
  bool _cargaIniciada = false;
  bool _generando = false;
  bool _cargandoPropuestas = false;
  bool _escribiendo = false;
  bool _esperandoRespuesta = false;

  /// Sube al borrar la conversación para descartar respuestas en vuelo.
  int _generacionConversacion = 0;

  /// Acción destructiva elegida en la hoja del engranaje.
  static final Object _accionBorrarHistorial = Object();

  final TextEditingController _textoController = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_EntradaChat> _mensajes = <_EntradaChat>[];

  late final ChatPort _chatService;
  late final ChatMemoryService _chatMemory;

  @override
  void initState() {
    super.initState();
    _chatService = widget.chatService ?? ChatService();
    _chatMemory = widget.chatMemory ?? ChatMemoryService();
    widget.viewModel.addListener(_onChanged);
    // TASK-016: el inventario puede ser compartido con P11. Solo se pide la
    // carga si nadie más la inició ya.
    if (!_cargaIniciada &&
        widget.viewModel.estadoArmario == WardrobeStatus.loading &&
        !widget.viewModel.armarioCargado) {
      _cargaIniciada = true;
      widget.viewModel.reintentarCarga();
    }
    _mensajes.addAll(_bienvenida());
    _restaurarHistorial();
  }

  /// Bienvenida inicial: se reutiliza al borrar la conversación. Es neutra:
  /// no inventa ni fija el nombre de la usuaria.
  List<_EntradaChat> _bienvenida() => const <_EntradaChat>[
    _EntradaChat(
      MensajeChat.asistente(
        'Hola, ¿qué ocasión tienes hoy? Puedo armar un look con tus prendas '
        'disponibles o planificar tu semana.',
      ),
      persistible: false,
    ),
  ];

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    _textoController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// TASK-023/Fase A: si P18 es pestaña del shell, el `InheritedWidget` lo
  /// devuelve a «Armario» sin apilar rutas. Como ruta apilada, `pop()`.
  void _volver() {
    final scope = VolverAlArmarioScope.of(context);
    if (scope != null) {
      scope.onVolverAlArmario();
      return;
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  void _desplazar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) {
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  String _fechaVisible(DateTime fecha) =>
      '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';

  /// Fecha civil reconocida en el último mensaje persistible de la usuaria:
  /// «hoy», «mañana» o el próximo día de la semana mencionado. Si no menciona
  /// ninguna, es `null` y la tarjeta pide elegir la fecha.
  DateTime? get _fechaReconocida {
    for (final entrada in _mensajes.reversed) {
      if (entrada.persistible &&
          entrada.mensaje.autor == AutorMensaje.usuaria) {
        return fechaSugeridaEnTexto(entrada.mensaje.texto, widget.reloj());
      }
    }
    return null;
  }

  /// «Agendar» de la tarjeta: calendario en español (locale intacto) con el
  /// tema Old Money y fecha fijada en el ViewModel, que la usa al guardar.
  /// Parte de la fecha reconocida si aún no se eligió ninguna.
  Future<void> _elegirFechaDesdeTarjeta() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: widget.viewModel.fecha ?? _fechaReconocida ?? widget.reloj(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      locale: const Locale('es'),
      builder: (contexto, hijo) {
        if (hijo == null) {
          return const SizedBox.shrink();
        }
        return Theme(
          data: Theme.of(contexto).copyWith(
            datePickerTheme: DatePickerThemeData(
              backgroundColor: StyleMateColors.oldMoneyCream,
              headerBackgroundColor: _cafeOscuro,
              headerForegroundColor: StyleMateColors.oldMoneyCream,
              dividerColor: StyleMateColors.oldMoneyLine,
              dayForegroundColor: const WidgetStatePropertyAll<Color>(
                _cafeOscuro,
              ),
              dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>(
                (estados) => estados.contains(WidgetState.selected)
                    ? StyleMateColors.oldMoneyGold
                    : null,
              ),
              dayOverlayColor: WidgetStatePropertyAll<Color>(
                StyleMateColors.oldMoneyGold.withValues(alpha: 0.2),
              ),
              todayForegroundColor: const WidgetStatePropertyAll<Color>(
                _cafeOscuro,
              ),
              todayBorder: const BorderSide(
                color: StyleMateColors.oldMoneyGold,
              ),
              yearForegroundColor: const WidgetStatePropertyAll<Color>(
                _cafeOscuro,
              ),
              yearBackgroundColor: WidgetStateProperty.resolveWith<Color?>(
                (estados) => estados.contains(WidgetState.selected)
                    ? StyleMateColors.oldMoneyGold
                    : null,
              ),
              cancelButtonStyle: TextButton.styleFrom(
                foregroundColor: _cafeOscuro,
              ),
              confirmButtonStyle: TextButton.styleFrom(
                foregroundColor: StyleMateColors.oldMoneyGold,
              ),
            ),
          ),
          child: hijo,
        );
      },
    );
    if (elegida == null || !mounted) {
      return;
    }
    widget.viewModel.setFecha(elegida);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Fecha elegida: ${_fechaVisible(elegida)}')),
      );
  }

  /// Envía el texto escrito al chat real: guarda el mensaje, muestra la
  /// burbuja «Escribiendo...» y añade la respuesta. Un fallo se muestra como
  /// aviso no persistido y nunca borra el mensaje de la usuaria.
  Future<void> _enviarTexto() => _enviarTextoCon(_textoController.text.trim());

  /// Misma acción para la entrada escrita y para «Cambiar» de la tarjeta.
  Future<void> _enviarTextoCon(String texto) async {
    if (texto.isEmpty || _esperandoRespuesta) {
      return;
    }
    final generacion = _generacionConversacion;
    _textoController.clear();
    setState(() {
      _mensajes.add(_EntradaChat(MensajeChat.usuaria(texto)));
      _esperandoRespuesta = true;
      _escribiendo = true;
    });
    await _persistir();
    _desplazar();
    try {
      final respuesta = await _chatService.responder(_ultimosParaEnviar());
      if (!mounted || generacion != _generacionConversacion) {
        return;
      }
      setState(() {
        _escribiendo = false;
        _esperandoRespuesta = false;
        _mensajes.add(
          _EntradaChat(
            MensajeChat.asistente(respuesta.message),
            outfitData: respuesta.outfitData,
          ),
        );
      });
      await _persistir();
    } on ChatException catch (error) {
      if (generacion == _generacionConversacion) {
        _mostrarErrorChat(error.mensaje);
      }
    } catch (_) {
      if (generacion == _generacionConversacion) {
        _mostrarErrorChat(const ChatErrorServidor().mensaje);
      }
    }
    _desplazar();
  }

  void _mostrarErrorChat(String texto) {
    if (!mounted) {
      return;
    }
    setState(() {
      _escribiendo = false;
      _esperandoRespuesta = false;
      _mensajes.add(
        _EntradaChat(
          MensajeChat.asistente(texto),
          esError: true,
          persistible: false,
        ),
      );
    });
  }

  /// Mensajes reales de la conversación: sin avisos locales ni errores.
  /// La tarjeta viaja solo en la memoria local, nunca en la petición.
  List<ChatMensaje> _mensajesPersistibles() => <ChatMensaje>[
    for (final entrada in _mensajes)
      if (entrada.persistible && !entrada.esError)
        entrada.mensaje.autor == AutorMensaje.usuaria
            ? ChatMensaje.usuaria(entrada.mensaje.texto)
            : ChatMensaje.asistente(
                entrada.mensaje.texto,
                outfitData: entrada.outfitData,
              ),
  ];

  /// Contrato §2: solo viajan los últimos seis mensajes, incluido el recién
  /// escrito; el servidor vuelve a recortar como defensa en profundidad.
  List<ChatMensaje> _ultimosParaEnviar() {
    final mensajes = _mensajesPersistibles();
    if (mensajes.length <= ChatService.maxMensajesEnviados) {
      return mensajes;
    }
    return mensajes.sublist(mensajes.length - ChatService.maxMensajesEnviados);
  }

  Future<void> _persistir() =>
      _chatMemory.guardar(widget.viewModel.uid, _mensajesPersistibles());

  /// Restaura el historial vigente (incluido el outfit de cada respuesta); si
  /// expiró, la memoria lo borra y queda la bienvenida inicial ya visible.
  Future<void> _restaurarHistorial() async {
    final generacion = _generacionConversacion;
    final guardados = await _chatMemory.cargar(widget.viewModel.uid);
    if (!mounted ||
        generacion != _generacionConversacion ||
        guardados.isEmpty) {
      return;
    }
    setState(() {
      _mensajes
        ..clear()
        ..addAll(
          guardados.map(
            (mensaje) => _EntradaChat(
              mensaje.esUsuaria
                  ? MensajeChat.usuaria(mensaje.content)
                  : MensajeChat.asistente(mensaje.content),
              outfitData: mensaje.outfitData,
            ),
          ),
        );
    });
    _desplazar();
  }

  /// Acción secundaria destructiva de la hoja del engranaje: confirma, borra el
  /// historial y vuelve a la bienvenida. La retención elegida se conserva.
  Future<void> _pedirBorrarHistorial() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: const Text('Borrar conversación'),
        content: const Text(
          'Se borrará el historial de este chat en este dispositivo. '
          '¿Quieres continuar?',
        ),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('chat-borrar-cancelar'),
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey<String>('chat-borrar-confirmar'),
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) {
      return;
    }
    await _chatMemory.borrarHistorial(widget.viewModel.uid);
    if (!mounted) {
      return;
    }
    setState(() {
      _generacionConversacion++;
      _mensajes
        ..clear()
        ..addAll(_bienvenida());
      _textoController.clear();
      _escribiendo = false;
      _esperandoRespuesta = false;
    });
    _desplazar();
  }

  String _etiquetaDias(int dias) => dias == 1 ? '1 día' : '$dias días';

  /// Engranaje de la cabecera: retención del historial y borrado de la
  /// conversación en una misma hoja inferior.
  Future<void> _abrirRetencionHistorial() async {
    final uid = widget.viewModel.uid;
    final actual = await _chatMemory.leerRetencion(uid);
    if (!mounted) {
      return;
    }
    final elegido = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: StyleMateColors.oldMoneyCream,
      builder: (contextoHoja) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  'Retención del historial',
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: StyleMateColors.oldMoneyText,
                  ),
                ),
              ),
              for (final dias in ChatMemoryService.retencionesDisponibles)
                RadioListTile<int>(
                  key: ValueKey<String>('retencion-$dias'),
                  value: dias,
                  // ignore: deprecated_member_use
                  groupValue: actual,
                  // ignore: deprecated_member_use
                  onChanged: (valor) => Navigator.of(contextoHoja).pop(valor),
                  title: Text(_etiquetaDias(dias)),
                  activeColor: StyleMateColors.oldMoneyGold,
                ),
              const Divider(color: StyleMateColors.oldMoneyLine, height: 1),
              ListTile(
                key: const ValueKey<String>('chat-borrar-historial'),
                leading: const Icon(
                  flutter.Icons.delete_outline,
                  color: StyleMateColors.oldMoneyText,
                ),
                title: const Text(
                  'Borrar historial',
                  style: TextStyle(color: StyleMateColors.oldMoneyText),
                ),
                subtitle: const Text(
                  'Borra esta conversación de este dispositivo.',
                  style: TextStyle(color: StyleMateColors.oldMoneyMuted),
                ),
                onTap: () =>
                    Navigator.of(contextoHoja).pop(_accionBorrarHistorial),
              ),
            ],
          ),
        ),
      ),
    );
    if (elegido == null || !mounted) {
      return;
    }
    if (identical(elegido, _accionBorrarHistorial)) {
      await _pedirBorrarHistorial();
      return;
    }
    final dias = elegido as int;
    await _chatMemory.guardarRetencion(uid, dias);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Historial configurado para ${_etiquetaDias(dias)}'),
        ),
      );
  }

  /// Ejecuta la generación con IA (TASK-157) usando la fecha actual si aún no
  /// se eligió una, y degrada al motor local con aviso si el backend falla.
  ///
  /// TASK-198 retiró el chip «Generar outfit»; se conserva el flujo aceptado en
  /// TASK-157 y su visor hasta que ORQ decida otra entrada o su retirada.
  // ignore: unused_element
  Future<void> _generar() async {
    if (_generando || widget.viewModel.anclaNoDisponible) {
      return;
    }
    if (widget.viewModel.fecha == null) {
      widget.viewModel.setFecha(DateTime.now());
    }
    _generando = true;
    setState(() => _cargandoPropuestas = true);
    try {
      await widget.viewModel.sincronizarInventario();
      if (!mounted) {
        return;
      }
      final remoto = await widget.viewModel.generarPropuestasRemotas();
      if (!mounted) {
        return;
      }
      if (remoto) {
        setState(() => _cargandoPropuestas = false);
        await _mostrarPropuestasRemotas();
        return;
      }
      final aviso = widget.viewModel.avisoGeneracion;
      if (aviso != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(aviso)));
      }
      final contexto = widget.viewModel.contexto;
      final accion = await Navigator.of(context).pushNamed<String>(
        OutfitRoutes.resultados,
        arguments: OutfitResultadosArgumentos(
          contexto: contexto,
          ancla: widget.viewModel.ancla,
        ),
      );
      if (!mounted || accion != 'cambiarPreferencia') {
        return;
      }
      _agregarMensajeAsistente(
        'Puedes ajustar el tipo de calzado en la pantalla de propuestas.',
      );
    } finally {
      _generando = false;
      if (mounted && _cargandoPropuestas) {
        setState(() => _cargandoPropuestas = false);
      }
    }
  }

  void _agregarMensajeAsistente(String texto) {
    setState(() => _mensajes.add(_EntradaChat(MensajeChat.asistente(texto))));
    _desplazar();
  }

  /// TASK-157: visor de las cinco propuestas con avance local.
  Future<void> _mostrarPropuestasRemotas() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StyleMateTheme.complementary,
    builder: (_) => _PropuestasRemotasSheet(viewModel: widget.viewModel),
  );

  /// RF-318: vuelve a la ficha P15 sin cambiar la disponibilidad.
  void _verEstadoPrenda() {
    final accion = widget.onVerEstadoPrenda;
    if (accion != null) {
      accion();
      return;
    }
    final ancla = widget.viewModel.ancla;
    if (ancla == null) {
      return;
    }
    Navigator.of(context)
        .pushNamed(WardrobeRoutes.garmentDetail, arguments: ancla);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final ancla = viewModel.ancla;
    return Scaffold(
      backgroundColor: StyleMateColors.oldMoneyBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _cabecera(),
            if (ancla != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: _franjaAncla(viewModel),
              ),
            if (viewModel.anclaNoDisponible)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: _avisoAnclaNoDisponible(),
              ),
            Expanded(child: _chat()),
            _zonaInferior(),
          ],
        ),
      ),
    );
  }

  Widget _cabecera() {
    return Container(
      color: StyleMateColors.oldMoneyBackground,
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          IconButton(
            key: const ValueKey<String>('volver-generar-outfit'),
            tooltip: 'Volver',
            onPressed: _volver,
            icon: const Icon(
              flutter.Icons.arrow_back,
              color: StyleMateColors.oldMoneyText,
            ),
          ),
          IconButton(
            key: const ValueKey<String>('chat-retencion'),
            tooltip: 'Ajustes del chat',
            onPressed: _abrirRetencionHistorial,
            icon: const Icon(
              flutter.Icons.settings_outlined,
              color: StyleMateColors.oldMoneyText,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const <Widget>[
                Text(
                  'SM',
                  key: ValueKey<String>('chat-monograma'),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontSize: 26,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: StyleMateColors.oldMoneyGold,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Estilista IA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: StyleMateColors.oldMoneyText,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  'Atelier personal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w500,
                    color: StyleMateColors.oldMoneyMuted,
                  ),
                ),
              ],
            ),
          ),
          // Simetría con los dos IconButton de la izquierda para centrar «SM».
          const SizedBox(width: 96),
        ],
      ),
    );
  }

  Widget _chat() {
    return Container(
      color: StyleMateColors.oldMoneyBackground,
      child: SingleChildScrollView(
        key: const ValueKey<String>('chat-mensajes'),
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final entrada in _mensajes) ...<Widget>[
              if (entrada.esError)
                _burbujaError(entrada.mensaje.texto)
              else
                _Burbuja(mensaje: entrada.mensaje),
              if (entrada.outfitData != null)
                ChatOutfitCard(
                  outfit: entrada.outfitData!,
                  armario: widget.viewModel.wardrobe.garments,
                  temperatura: widget.viewModel.temperaturaConsultada,
                  fechaReconocida: _fechaReconocida,
                  onElegirFecha: _elegirFechaDesdeTarjeta,
                  onCambiar: () {
                    _enviarTextoCon('Otro look');
                  },
                ),
            ],
            if (_escribiendo)
              const _Burbuja(
                key: ValueKey<String>('chat-escribiendo'),
                mensaje: MensajeChat.asistente('Escribiendo...'),
              ),
          ],
        ),
      ),
    );
  }

  /// Aviso de error del chat: burbuja honesta que no se persiste ni se envía.
  Widget _burbujaError(String texto) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Aviso del asistente: $texto',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: StyleMateTheme.error,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StyleMateTheme.colorOnError.withValues(alpha: 0.4),
            ),
          ),
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: StyleMateTheme.contrast,
            ),
          ),
        ),
      ),
    );
  }

  Widget _franjaAncla(OutfitGenerationViewModel viewModel) {
    final foto = viewModel.fotoAncla;
    final etiqueta = viewModel.etiquetaAncla ?? 'tu prenda';
    return Semantics(
      container: true,
      label: 'Prenda fija. Combinando con: $etiqueta',
      child: Container(
        key: const ValueKey<String>('franja-ancla'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 48,
                height: 48,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel: 'Foto propia de $etiqueta',
                  cacheWidth: 96,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Combinando con: $etiqueta',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avisoAnclaNoDisponible() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-ancla-no-disponible'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              mensajeAnclaNoDisponible,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: const ValueKey<String>('ver-estado-prenda'),
                onPressed: _verEstadoPrenda,
                style: OutlinedButton.styleFrom(
                  foregroundColor: StyleMateTheme.contrast,
                  side: const BorderSide(color: StyleMateTheme.primary),
                ),
                child: const Text('Ver estado de la prenda'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _zonaInferior() {
    return Container(
      color: StyleMateColors.oldMoneyBackground,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_cargandoPropuestas) ...[
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Creando los mejores looks para ti...',
                      style: TextStyle(
                        fontSize: 12,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          _barraEscribir(),
        ],
      ),
    );
  }

  Widget _barraEscribir() {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: const BorderSide(color: StyleMateColors.oldMoneyGold),
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            key: const ValueKey<String>('chat-entrada'),
            controller: _textoController,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _enviarTexto(),
            decoration: InputDecoration(
              hintText: 'Pregúntale a tu estilista...',
              hintStyle: const TextStyle(color: StyleMateColors.oldMoneyMuted),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: borde,
              enabledBorder: borde,
              focusedBorder: borde.copyWith(
                borderSide: const BorderSide(
                  color: StyleMateColors.oldMoneyGold,
                  width: 1.5,
                ),
              ),
              suffixIcon: IconButton(
                key: const ValueKey<String>('chat-microfono'),
                tooltip: 'Dictar',
                onPressed: () {},
                icon: const Icon(
                  flutter.Icons.mic,
                  color: StyleMateColors.oldMoneyText,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: StyleMateColors.oldMoneyGold,
          shape: const CircleBorder(),
          child: IconButton(
            key: const ValueKey<String>('chat-enviar'),
            tooltip: 'Enviar',
            onPressed: _enviarTexto,
            icon: const Icon(
              flutter.Icons.arrow_upward,
              color: StyleMateColors.oldMoneyText,
            ),
          ),
        ),
      ],
    );
  }
}

/// Burbuja del chat: asistente crema con borde dorado a la izquierda y
/// usuaria café oscuro con texto crema a la derecha.
///
/// Se conserva una etiqueta semántica por mensaje.
class _Burbuja extends StatelessWidget {
  const _Burbuja({super.key, required this.mensaje});

  /// Café oscuro exacto de las burbujas de la usuaria.
  static const Color fondoUsuaria = _cafeOscuro;

  final MensajeChat mensaje;

  @override
  Widget build(BuildContext context) {
    final esAsistente = mensaje.autor == AutorMensaje.asistente;
    final texto = Text(
      mensaje.texto,
      style: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: esAsistente
            ? StyleMateColors.oldMoneyText
            : StyleMateColors.oldMoneyCream,
      ),
    );
    final contenido = Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: esAsistente ? StyleMateColors.oldMoneyCream : fondoUsuaria,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(esAsistente ? 4 : 16),
          topRight: Radius.circular(esAsistente ? 16 : 4),
          bottomLeft: const Radius.circular(16),
          bottomRight: const Radius.circular(16),
        ),
        border: esAsistente
            ? Border.all(color: StyleMateColors.oldMoneyGold)
            : null,
      ),
      child: texto,
    );

    return Semantics(
      container: true,
      label: '${esAsistente ? 'Asistente de estilo' : 'Tú'}: ${mensaje.texto}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Align(
          alignment: esAsistente ? Alignment.centerLeft : Alignment.centerRight,
          child: contenido,
        ),
      ),
    );
  }
}

/// TASK-157: visor de las cinco propuestas del endpoint con avance local.
///
/// «No me gusta» y «Regenerar» comparten la misma acción: avanzan 2..5 sin
/// volver a llamar al backend; solo la quinta pide cinco nuevas.
class _PropuestasRemotasSheet extends StatefulWidget {
  const _PropuestasRemotasSheet({required this.viewModel});

  final OutfitGenerationViewModel viewModel;

  @override
  State<_PropuestasRemotasSheet> createState() =>
      _PropuestasRemotasSheetState();
}

class _PropuestasRemotasSheetState extends State<_PropuestasRemotasSheet> {
  bool _avanzando = false;

  Future<void> _siguiente() async {
    if (_avanzando) {
      return;
    }
    setState(() => _avanzando = true);
    await widget.viewModel.siguientePropuestaRemota();
    if (mounted) {
      setState(() => _avanzando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final propuesta = viewModel.propuestaRemotaActual;
    if (propuesta == null) {
      return const SizedBox.shrink();
    }
    final fotos = <String>[
      for (final item in propuesta.items)
        if ((viewModel.prendaPorId(item.garmentId)?.photoUrl ?? '').isNotEmpty)
          viewModel.prendaPorId(item.garmentId)!.photoUrl!,
    ];
    final aviso = viewModel.avisoGeneracion;
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  height: constraints.maxWidth,
                  child: StyleMateOutfitFlatlay(fotos: fotos),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                viewModel.posicionRemota,
                key: const ValueKey<String>('posicion-propuesta'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
              if (propuesta.explicacion.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  propuesta.explicacion,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.muted,
                  ),
                ),
              ],
              if (aviso != null) ...[
                const SizedBox(height: 6),
                Text(
                  aviso,
                  key: const ValueKey<String>('aviso-respaldo-generacion'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.muted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: StyleMateButton(
                        key: const ValueKey<String>('no-me-gusta-remota'),
                        label: 'No me gusta',
                        variant: StyleMateButtonType.secondary,
                        onPressed: _avanzando ? null : _siguiente,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: StyleMateButton(
                        key: const ValueKey<String>('regenerar-remota'),
                        label: 'Regenerar',
                        onPressed: _avanzando ? null : _siguiente,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              StyleMateButton(
                label: 'Cerrar',
                variant: StyleMateButtonType.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entrada visible del chat.
///
/// Distingue los mensajes reales de la conversación (persistibles y enviables
/// al backend) de los avisos locales: errores y guiones de bienvenida/fecha,
/// que ni se guardan ni viajan al modelo. [outfitData] acompaña solo a las
/// respuestas del asistente y se guarda en la memoria local.
class _EntradaChat {
  const _EntradaChat(
    this.mensaje, {
    this.esError = false,
    this.persistible = true,
    this.outfitData,
  });

  final MensajeChat mensaje;
  final bool esError;
  final bool persistible;
  final OutfitData? outfitData;
}

/// Días de la semana normalizados (sin tildes), en el orden de
/// [DateTime.weekday]: lunes = 1 … domingo = 7.
const List<String> _diasSemana = <String>[
  'lunes',
  'martes',
  'miercoles',
  'jueves',
  'viernes',
  'sabado',
  'domingo',
];

/// Minúsculas y sin tildes/ñ para reconocer las palabras del mensaje.
String _normalizarTexto(String texto) {
  const conTilde = 'áéíóúüñ';
  const sinTilde = 'aeiouun';
  var resultado = texto.toLowerCase();
  for (var i = 0; i < conTilde.length; i++) {
    resultado = resultado.replaceAll(conTilde[i], sinTilde[i]);
  }
  return resultado;
}

/// Palabra completa dentro del texto ya normalizado (sin confundir «hoy» con
/// «hoyos»).
bool _menciona(String textoNormalizado, String palabra) {
  final patron = RegExp('(^|[^a-z])${RegExp.escape(palabra)}([^a-z]|\$)');
  return patron.hasMatch(textoNormalizado);
}

/// Fecha civil reconocida en [texto]: «hoy», «mañana» o la próxima aparición
/// estrictamente futura del día de la semana mencionado.
///
/// Devuelve `null` si no menciona ninguna fecha; nunca inventa una. [ahora]
/// permite fijar el día de referencia en las pruebas.
DateTime? fechaSugeridaEnTexto(String texto, DateTime ahora) {
  final normalizado = _normalizarTexto(texto);
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  if (_menciona(normalizado, 'hoy')) {
    return hoy;
  }
  if (_menciona(normalizado, 'manana')) {
    return DateTime(hoy.year, hoy.month, hoy.day + 1);
  }
  for (var i = 0; i < _diasSemana.length; i++) {
    if (!_menciona(normalizado, _diasSemana[i])) {
      continue;
    }
    var dias = (i + 1 - hoy.weekday) % 7;
    if (dias == 0) {
      dias = 7;
    }
    return DateTime(hoy.year, hoy.month, hoy.day + dias);
  }
  return null;
}
