import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_spacing.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/assistant/widgets/assistant_flat_lay.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show
        cambiarItem,
        mensajeAnclaNoSustituible,
        motivoSinSustituto,
        OutfitEngine;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/cero_resultado.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';

/// Resultado 2D del asistente: muestra la propuesta real del motor como un
/// `flat-lay` armado solo con las fotos propias de las prendas elegidas.
///
/// Reutiliza el [OutfitEngine] existente (misma semilla determinista que P19),
/// la sustitución de una pieza ([cambiarItem]) y el [OutfitSaveController] de
/// guardado. No consulta la API del agente, no registra uso y no dibuja una
/// silueta ni una prenda que no esté en el armario.
class AssistantOutfitResultScreen extends StatefulWidget {
  const AssistantOutfitResultScreen({
    super.key,
    required this.contexto,
    this.engine,
    this.saveController,
    this.alGuardarConExito,
  });

  /// Instantánea construida por `OutfitGenerationViewModel.contexto`.
  final OutfitContext contexto;

  /// Inyectables para pruebas; por defecto el motor determinista y el guardado
  /// real de outfits.
  final OutfitEngine? engine;
  final OutfitSaveController? saveController;

  /// Cuando se entrega, el guardado exitoso cierra esta pantalla y avisa al
  /// chat para que conserve la conversación y muestre el mensaje de cierre.
  final VoidCallback? alGuardarConExito;

  @override
  State<AssistantOutfitResultScreen> createState() =>
      _AssistantOutfitResultScreenState();
}

class _AssistantOutfitResultScreenState
    extends State<AssistantOutfitResultScreen> {
  late final OutfitEngine _motor;
  late final OutfitSaveController _guardado;
  late final bool _guardadoPropio;

  late GenerationResult _resultado;
  late List<OutfitProposal> _propuestas;
  late Map<String, Garment> _inventario;
  int _indice = 0;
  String? _avisoCambio;

  /// Marca local de «me gusta»: solo presentación, no persiste.
  bool _gustado = false;

  /// Marca local de «no me gusta»: se pinta al tocar y acompaña al avance de
  /// propuesta, igual que el corazón. No persiste ni aprende.
  bool _disgustado = false;

  bool _avisoGuardadoEnviado = false;

  /// TASK-146/153: prenda cambiada manualmente que se conserva al recombinar.
  String? _prendaFijadaId;

  /// TASK-153: firmas ya mostradas. Evita repetir la misma combinación en usos
  /// sucesivos de «Otra propuesta» o «Combinar conservando».
  final Set<String> _vistas = <String>{};

  @override
  void initState() {
    super.initState();
    _motor = widget.engine ?? const OutfitEngine();
    _guardadoPropio = widget.saveController == null;
    _guardado =
        widget.saveController ??
        OutfitSaveController(
          service: DefaultSavedOutfitService(),
          uid: widget.contexto.uid,
        );
    _guardado.addListener(_onGuardado);
    _inventario = <String, Garment>{
      for (final prenda in <Garment>[
        ...widget.contexto.prendasElegibles,
        ...widget.contexto.accesoriosElegibles,
        ...widget.contexto.carterasElegibles,
      ])
        if (prenda.id.isNotEmpty) prenda.id: prenda,
    };
    _resultado = _motor.generate(
      widget.contexto,
      semilla: OutfitEngine.semillaPara(widget.contexto),
    );
    _propuestas = List<OutfitProposal>.of(_resultado.outfits);
    _vistas.addAll(_propuestas.map(OutfitEngine.firmaCompleta));
  }

  void _onGuardado() {
    if (!mounted) {
      return;
    }
    if (_guardado.estado == EstadoGuardado.guardado && !_avisoGuardadoEnviado) {
      _avisoGuardadoEnviado = true;
      if (widget.alGuardarConExito != null) {
        Navigator.of(context).pop(true);
        return;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _guardado.removeListener(_onGuardado);
    if (_guardadoPropio) {
      _guardado.dispose();
    }
    super.dispose();
  }

  OutfitProposal? get _propuestaActual =>
      _propuestas.isEmpty ? null : _propuestas[_indice];

  String _etiquetaDe(String id) {
    final prenda = _inventario[id];
    if (prenda == null) {
      return 'Prenda';
    }
    final nombre = prenda.nombreEtiqueta?.trim() ?? '';
    return nombre.isNotEmpty
        ? nombre
        : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
  }

  String _resumenSeleccion() {
    final ocasion = GenerationOptions.etiquetaOcasion(
      widget.contexto.ocasion ?? '',
    );
    final clima = GenerationOptions.etiquetaClima(widget.contexto.clima ?? '');
    final tipoCalzado = widget.contexto.tipoCalzado;
    // «Cualquiera» es el valor por defecto: no aporta y se omite del resumen.
    final calzado =
        tipoCalzado == null || tipoCalzado == TipoCalzadoOptions.cualquieraId
        ? null
        : TipoCalzadoOptions.etiqueta(tipoCalzado);
    return <String>[
      if (ocasion.isNotEmpty) 'Ocasión: $ocasion',
      if (clima.isNotEmpty) 'Clima: $clima',
      if (calzado != null && calzado.isNotEmpty) 'Calzado: $calzado',
    ].join(' · ');
  }

  void _volverAlCloset() => Navigator.of(context).pop();

  /// TASK-153: regenera un outfit COMPLETO desde el motor (nunca reutiliza la
  /// lista actual, que podía cambiar solo una pieza) y muestra el mensaje
  /// «Regenerar outfit» en cada uso, haya o no una prenda conservada.
  void _otraOpcion() {
    final resultado = _motor.generarOpcionesNuevas(
      widget.contexto,
      semilla: OutfitEngine.semillaPara(widget.contexto),
      prendaFijadaId: _prendaFijadaId,
      excluir: _vistas,
      referencia: _propuestaActual,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Regenerar outfit')));
    setState(() {
      if (resultado.outfits.isEmpty) {
        _avisoCambio = resultado.explicacion;
        return;
      }
      _mostrarNueva(resultado.outfits.first);
    });
  }

  /// Fija una propuesta recién generada como la visible y la marca como vista.
  /// Debe llamarse dentro de `setState`.
  void _mostrarNueva(OutfitProposal propuesta) {
    _vistas.add(OutfitEngine.firmaCompleta(propuesta));
    _propuestas = <OutfitProposal>[propuesta];
    _indice = 0;
    _avisoCambio = null;
    _gustado = false;
    _disgustado = false;
  }

  /// TASK-145: el dislike solo deja marca, igual que el corazón. No cambia ni
  /// descarta la propuesta: para cambiarla se usa «Otra propuesta» o «Cambiar
  /// prenda».
  void _dislike() {
    setState(() {
      _disgustado = !_disgustado;
      if (_disgustado) {
        _gustado = false;
      }
    });
  }

  /// TASK-153: nuevas combinaciones conservando la prenda marcada y variando
  /// todo lo demás. Cada pulsación excluye las ya vistas, así que ofrece una
  /// opción nueva hasta agotar las combinaciones disponibles.
  void _combinarConservando() {
    final fijada = _prendaFijadaId;
    if (fijada == null) {
      return;
    }
    final resultado = _motor.generarOpcionesNuevas(
      widget.contexto,
      semilla: OutfitEngine.semillaPara(widget.contexto),
      prendaFijadaId: fijada,
      excluir: _vistas,
      referencia: _propuestaActual,
    );
    setState(() {
      if (resultado.outfits.isEmpty) {
        _avisoCambio = resultado.explicacion;
        return;
      }
      _mostrarNueva(resultado.outfits.first);
    });
  }

  /// Botón general: lista breve de piezas y, al tocar una, sus reemplazos.
  /// Las flechas de cada pieza saltan directamente a [`_abrirReemplazos`].
  Future<void> _cambiarPieza() async {
    final propuesta = _propuestaActual;
    if (propuesta == null) {
      return;
    }
    final elegido = await showModalBottomSheet<ItemPropuesta>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StyleMateTheme.complementary,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: <Widget>[
            _cabeceraMini('Cambiar una prenda', sheetContext),
            const Text(
              'Elige la pieza que quieres sustituir. Las demás se conservan.',
              style: TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            for (final item in propuesta.items)
              _filaPrenda(
                clave: 'cambiar-pieza-${item.rol.name}-${item.posicion}',
                garmentId: item.garmentId,
                rol: item.rol.etiqueta,
                accion: 'Cambiar',
                onTap: () => Navigator.of(sheetContext).pop(item),
              ),
          ],
        ),
      ),
    );
    if (!mounted || elegido == null) {
      return;
    }
    await _abrirReemplazos(elegido);
  }

  /// TASK-126: TODAS las prendas disponibles del inventario de la sesión con
  /// el mismo rol que [item], excluyendo las ya usadas en la propuesta actual
  /// y ordenadas por nombre. No se filtra por ocasión, clima ni criterios: el
  /// motor decide al aplicar la elegida con `prendaIdForzada`.
  List<Garment> alternativasParaItem(ItemPropuesta item) {
    final propuesta = _propuestaActual;
    if (propuesta == null) {
      return const <Garment>[];
    }
    final usados = <String>{
      for (final usado in propuesta.items) usado.garmentId,
    };
    final alternativas = <Garment>[
      for (final prenda in _inventario.values)
        if (prenda.id.isNotEmpty &&
            OutfitEngine.rolDe(prenda) == item.rol &&
            prenda.activa &&
            prenda.estaDisponible &&
            !usados.contains(prenda.id))
          prenda,
    ];
    alternativas.sort(
      (a, b) =>
          _etiquetaDe(a.id)
              .toLowerCase()
              .compareTo(_etiquetaDe(b.id).toLowerCase()),
    );
    return alternativas;
  }

  /// Clave visual de agrupación de un accesorio: «Cabello» engloba sus IDs
  /// existentes; los no agrupados conservan su propia etiqueta y la clave es
  /// la etiqueta visible.
  String _claveGrupoAccesorio(Garment prenda) =>
      SubcategoriaCatalog.grupoAccesorioDe(prenda.subcategoria);

  /// Mini-vista directa: todas las prendas reales disponibles del mismo tipo.
  /// En accesorios se agrupa por subcategoría (TASK-126) y la elección final se
  /// aplica con `prendaIdForzada`, sin cambiar el motor.
  Future<void> _abrirReemplazos(ItemPropuesta elegido) async {
    final propuesta = _propuestaActual;
    if (propuesta == null) {
      return;
    }
    if (elegido.garmentId == widget.contexto.anclaId) {
      setState(() => _avisoCambio = mensajeAnclaNoSustituible);
      return;
    }
    final inventario = _inventario.values.toList(growable: false);
    final candidatas = alternativasParaItem(elegido);
    if (candidatas.isEmpty) {
      setState(() => _avisoCambio = motivoSinSustituto);
      return;
    }

    final grupos = <String, List<Garment>>{};
    if (elegido.rol == RolPrenda.accesorio) {
      for (final prenda in candidatas) {
        grupos
            .putIfAbsent(_claveGrupoAccesorio(prenda), () => <Garment>[])
            .add(prenda);
      }
    }

    final reemplazo = await showModalBottomSheet<Garment>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StyleMateTheme.complementary,
      builder: (sheetContext) {
        if (grupos.length <= 1) {
          return _hojaReemplazos(
            sheetContext,
            elegido,
            grupos.isEmpty ? candidatas : grupos.values.first,
          );
        }
        final actual = _inventario[elegido.garmentId];
        var grupoActivo = actual == null
            ? grupos.keys.first
            : _claveGrupoAccesorio(actual);
        if (!grupos.containsKey(grupoActivo)) {
          grupoActivo = grupos.keys.first;
        }
        return StatefulBuilder(
          builder: (contextoHoja, setHoja) => _hojaReemplazos(
            contextoHoja,
            elegido,
            grupos[grupoActivo] ?? candidatas,
            grupos: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final entrada in grupos.entries)
                  ChoiceChip(
                    key: ValueKey<String>('cambiar-grupo-${entrada.key}'),
                    label: Text('${entrada.key} (${entrada.value.length})'),
                    selected: entrada.key == grupoActivo,
                    onSelected: (_) => setHoja(() => grupoActivo = entrada.key),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || reemplazo == null) {
      return;
    }
    final cambio = cambiarItem(
      propuesta,
      elegido.rol,
      elegido.posicion,
      inventario,
      propuesta.criterios,
      widget.contexto.anclaId,
      prendaIdForzada: reemplazo.id,
    );
    setState(() {
      _propuestas[_indice] = cambio.propuesta;
      _avisoCambio = cambio.aviso;
      // La prenda elegida queda fija: no se vuelve a cambiar salvo que la
      // usuaria regenere el outfit.
      if (cambio.sustituido) {
        _disgustado = false;
        // TASK-146/153: se recuerda la prenda cambiada para recombinar sin
        // perderla y se marca la propuesta como ya vista.
        _prendaFijadaId = reemplazo.id;
        _vistas.add(OutfitEngine.firmaCompleta(cambio.propuesta));
      }
    });
  }

  /// Contenido común de la hoja de reemplazos: cabecera, grupos opcionales y
  /// la lista de prendas reales.
  Widget _hojaReemplazos(
    BuildContext sheetContext,
    ItemPropuesta elegido,
    List<Garment> visibles, {
    Widget? grupos,
  }) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: <Widget>[
          _cabeceraMini('Elige su reemplazo', sheetContext),
          Text(
            'Todas las prendas disponibles de tu armario para '
            '${elegido.rol.etiqueta.toLowerCase()}.',
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
          if (grupos != null) ...<Widget>[const SizedBox(height: 10), grupos],
          const SizedBox(height: 8),
          for (final prenda in visibles)
            _filaPrenda(
              clave: 'cambiar-alternativa-${prenda.id}',
              garmentId: prenda.id,
              rol: elegido.rol.etiqueta,
              accion: 'Usar',
              onTap: () => Navigator.of(sheetContext).pop(prenda),
            ),
        ],
      ),
    );
  }

  /// TASK-145: título centrado en la hoja y más arriba; el cierre se superpone
  /// a la derecha para no descentrar el texto.
  Widget _cabeceraMini(String titulo, BuildContext sheetContext) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Center(
            child: Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Cerrar',
              onPressed: () => Navigator.of(sheetContext).pop(),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _filaPrenda({
    required String clave,
    required String garmentId,
    required String rol,
    required String accion,
    required VoidCallback onTap,
  }) {
    final prenda = _inventario[garmentId];
    final esAncla = garmentId == widget.contexto.anclaId;
    final subtipo = SubcategoriaCatalog.etiqueta(prenda?.subcategoria);
    final detalle = subtipo.isEmpty ? rol : '$rol · $subtipo';
    return ListTile(
      key: ValueKey<String>(clave),
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 48,
          height: 48,
          child: StyleMatePhoto(
            imageUrl: prenda?.photoUrl,
            semanticLabel: 'Foto propia de ${_etiquetaDe(garmentId)}',
            cacheWidth: 96,
          ),
        ),
      ),
      title: Text(
        _etiquetaDe(garmentId),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.contrast,
        ),
      ),
      subtitle: Text(esAncla ? '$detalle · Prenda principal' : detalle),
      trailing: esAncla
          ? const Icon(Icons.lock_outline, color: StyleMateTheme.primary)
          : Text(
              accion,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.primary,
              ),
            ),
      onTap: onTap,
    );
  }

  Future<void> _guardar() async {
    final propuesta = _propuestaActual;
    if (propuesta == null || !_guardado.habilitado) {
      return;
    }
    await _guardado.guardar(propuesta: propuesta, contexto: widget.contexto);
  }

  @override
  Widget build(BuildContext context) {
    final propuesta = _propuestaActual;
    return StyleMateScreen(
      // TASK-145: encabezado más arriba, sin perder el margen seguro.
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _cabecera(),
          const SizedBox(height: 8),
          if (propuesta == null)
            _sinResultados()
          else
            _contenidoResultado(propuesta),
        ],
      ),
    );
  }

  /// Acción circular de solo icono con área táctil de 52 dp.
  Widget _accionIcono({
    required String clave,
    required IconData icono,
    required String etiqueta,
    required VoidCallback? onTap,
    bool activo = false,
  }) {
    return Semantics(
      button: true,
      label: etiqueta,
      child: Tooltip(
        message: etiqueta,
        child: InkWell(
          key: ValueKey<String>(clave),
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: activo
                  ? StyleMateTheme.accent.withValues(alpha: 0.18)
                  : StyleMateTheme.secondary,
              border: Border.all(
                color: activo
                    ? StyleMateTheme.accent
                    : StyleMateTheme.cardBorder,
              ),
            ),
            child: Icon(
              icono,
              size: 24,
              color: activo ? StyleMateTheme.accent : StyleMateTheme.contrast,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cabecera() {
    // TASK-145: título centrado de verdad (el botón de volver va en una capa
    // aparte para no desplazar el centro) y más arriba por la reducción del
    // padding superior de la pantalla.
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          const Center(
            child: Text(
              'Tu outfit',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Volver al closet',
              excludeSemantics: true,
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey<String>('asistente-resultado-volver'),
                  tooltip: 'Volver al closet',
                  onPressed: _volverAlCloset,
                  icon: const Icon(
                    Icons.arrow_back,
                    color: StyleMateTheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenidoResultado(OutfitProposal propuesta) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // TASK-126: solo las prendas; sin contador ni etiquetas textuales.
        // Collage limpio sobre blanco: sin tarjeta gris, borde ni sombra.
        KeyedSubtree(
          key: ValueKey<String>('asistente-propuesta-$_indice'),
          child: AssistantFlatLay(
            piezas: <AssistantFlatLayPieza>[
              for (final item in propuesta.items)
                if (_inventario[item.garmentId] != null)
                  AssistantFlatLayPieza(
                    rol: item.rol,
                    etiqueta: _etiquetaDe(item.garmentId),
                    fotoUrl: _inventario[item.garmentId]!.photoUrl,
                    posicion: item.posicion,
                  ),
            ],
          ),
        ),

        if (_avisoCambio != null) ...<Widget>[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _avisoCambio!,
              key: const ValueKey<String>('asistente-aviso-cambio'),
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
        ],
        // TASK-145: la fila de valoración baja para dejar respirar al collage.
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _accionIcono(
              clave: 'asistente-me-gusta',
              icono: _gustado ? Icons.favorite : Icons.favorite_border,
              etiqueta: 'Me gusta',
              activo: _gustado,
              onTap: () => setState(() {
                _gustado = !_gustado;
                if (_gustado) {
                  _disgustado = false;
                }
              }),
            ),
            const SizedBox(width: 18),
            _accionIcono(
              clave: 'asistente-otra-opcion',
              icono: _disgustado
                  ? Icons.thumb_down_alt
                  : Icons.thumb_down_alt_outlined,
              etiqueta: 'No me gusta',
              activo: _disgustado,
              onTap: _dislike,
            ),
            const SizedBox(width: 18),
            _accionIcono(
              clave: 'asistente-otra-propuesta',
              icono: Icons.autorenew,
              etiqueta: 'Otra propuesta',
              onTap: _otraOpcion,
            ),
          ],
        ),
        // TASK-145: acciones secundarias más pequeñas y más abajo.
        const SizedBox(height: 20),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 48,
                child: StyleMateButton(
                  key: const ValueKey<String>('asistente-cambiar-prenda'),
                  label: 'Cambiar prenda',
                  variant: StyleMateButtonType.secondary,
                  icon: Icons.swap_horiz,
                  expand: true,
                  onPressed: _cambiarPieza,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 48,
                child: StyleMateButton(
                  key: const ValueKey<String>('asistente-guardar'),
                  label: _guardado.estado == EstadoGuardado.guardando
                      ? 'Guardando…'
                      : 'Guardar outfit',
                  icon: Icons.bookmark_add_outlined,
                  expand: true,
                  isLoading: _guardado.estado == EstadoGuardado.guardando,
                  onPressed: _guardado.habilitado ? _guardar : null,
                ),
              ),
            ),
          ],
        ),
        // TASK-146: solo tras un cambio manual; conserva esa prenda y varía
        // el resto.
        if (_prendaFijadaId != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              height: 48,
              child: StyleMateButton(
                key: const ValueKey<String>('asistente-combinar-conservando'),
                label: 'Combinar conservando esta prenda',
                variant: StyleMateButtonType.secondary,
                icon: Icons.auto_awesome,
                expand: true,
                onPressed: _combinarConservando,
              ),
            ),
          ),
        if (_guardado.estado == EstadoGuardado.guardado) ...<Widget>[
          const SizedBox(height: 8),
          const Text(
            'Look guardado.',
            key: ValueKey<String>('asistente-guardado-ok'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
        ],
        if (_guardado.estado == EstadoGuardado.error) ...<Widget>[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _guardado.mensajeError ??
                  'No pudimos guardar el look. Inténtalo de nuevo.',
              key: const ValueKey<String>('asistente-guardado-error'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _sinResultados() {
    final cero = clasificarCeroResultado(widget.contexto, _resultado.estado);
    return Column(
      key: const ValueKey<String>('asistente-resultado-sin-coincidencias'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(StyleMateSpacing.md),
          decoration: BoxDecoration(
            color: StyleMateTheme.complementary,
            borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
            border: Border.all(color: StyleMateTheme.cardBorder),
          ),
          child: const AssistantFlatLay(piezas: <AssistantFlatLayPieza>[]),
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(
            cero.titulo,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          cero.explicacion,
          style: const TextStyle(
            fontSize: 13,
            color: StyleMateTheme.contrast,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          cero.nota,
          style: const TextStyle(
            fontSize: 12,
            color: StyleMateTheme.muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: StyleMateTheme.secondary,
            borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Qué puedes cambiar',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                switch (cero.motivo) {
                  MotivoCeroResultado.esenciales =>
                    'Agrega a tu armario las prendas esenciales que faltan '
                        '(parte superior, parte inferior o vestido, y calzado) '
                        'y vuelve a intentarlo.',
                  MotivoCeroResultado.clima =>
                    'Prueba con otro clima u otra ocasión: con la selección '
                        'actual ninguna prenda disponible cumple las reglas.',
                  MotivoCeroResultado.calzado =>
                    'Cambia el tipo de calzado o elige «Cualquiera» en el '
                        'clóset.',
                },
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Selección actual: ${_resumenSeleccion()}.',
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        StyleMateButton(
          key: const ValueKey<String>('asistente-volver-closet'),
          label: 'Volver al closet',
          icon: Icons.checkroom,
          expand: true,
          onPressed: _volverAlCloset,
        ),
      ],
    );
  }
}
