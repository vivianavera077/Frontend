// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_option_group.dart';
import 'package:stylemate/core/widgets/stylemate_outfit_flatlay.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_select.dart';
import 'package:stylemate/core/widgets/stylemate_state_chip.dart';
import 'package:stylemate/core/widgets/stylemate_toggle_row.dart';
// Scaffold conserva SafeArea y scroll propio.
import 'package:stylemate/core/widgets/stylemate_fashion_board.dart';
// Estados de carga usan componentes core en la vista.
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show mensajeAnclaNoDisponible;
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P18 — asistente «Generar outfit» (RF-301/302/303).
///
/// Prepara fecha/ocasión/clima y conserva el contexto en memoria. No muestra
/// tarjetas de ropa, no consulta un motor y no registra uso ni favoritos.
class GenerateOutfitScreen extends StatefulWidget {
  const GenerateOutfitScreen({
    super.key,
    required this.viewModel,
    this.onVerEstadoPrenda,
  });

  final OutfitGenerationViewModel viewModel;

  /// RF-318: acción «Ver estado de la prenda». Inyectable para pruebas; por
  /// defecto vuelve a P15 con la ficha y su selector de disponibilidad.
  final VoidCallback? onVerEstadoPrenda;

  @override
  State<GenerateOutfitScreen> createState() => _GenerateOutfitScreenState();
}

class _GenerateOutfitScreenState extends State<GenerateOutfitScreen> {
  bool _cargaIniciada = false;

  /// Evita dos navegaciones a P19 por doble tap en «Generar outfits».
  bool _generando = false;

  /// TASK-157: espera real de la petición al endpoint.
  bool _cargandoPropuestas = false;

  /// «Cambiar manualmente» devuelve el foco al primer radio de clima.
  final FocusNode _climaFocus = FocusNode();

  /// «Cambiar preferencia» en P19 devuelve el foco al selector de calzado.
  final FocusNode _calzadoFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    // TASK-016: el inventario puede ser compartido con P11. Solo se pide la
    // carga si nadie más la inició ya; así no hay dos `listMine` al montar el
    // `IndexedStack`, pero la ruta independiente de P18 sigue funcionando.
    if (!_cargaIniciada &&
        widget.viewModel.estadoArmario == WardrobeStatus.loading &&
        !widget.viewModel.armarioCargado) {
      _cargaIniciada = true;
      widget.viewModel.reintentarCarga();
    }
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    _climaFocus.dispose();
    _calzadoFocus.dispose();
    super.dispose();
  }

  /// TASK-023/Fase A: si P18 es pestaña del shell, el `InheritedWidget` lo
  /// devuelve a «Armario» (índice 0) sin apilar rutas ni perder el ViewModel.
  /// Como ruta apilada, `pop()` sin dato conserva fecha/ocasión/clima/calzado.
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

  /// P19 se apila sobre P18. Si pide cambiar la preferencia, se vuelve a
  /// «Cualquiera» y el foco regresa al selector, sin sustitución silenciosa.
  Future<void> _generar() async {
    if (_generando || widget.viewModel.anclaNoDisponible) {
      return;
    }
    _generando = true;
    setState(() => _cargandoPropuestas = true);
    try {
      // TASK-016 (corrección): el inventario pudo recargarse al volver a la
      // pestaña. Se resincroniza aquí y el contexto se construye DESPUÉS, con
      // las elegibles vigentes. Fecha/clima/calzado no se tocan; si no hay
      // calzado del tipo elegido, el motor responde sinCoincidencias.
      await widget.viewModel.sincronizarInventario();
      if (!mounted) {
        return;
      }
      // TASK-157: primero el endpoint; si responde, las cinco propuestas se
      // recorren en local. Si falla, se avisa y sigue el motor local de P19.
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
      widget.viewModel.setTipoCalzado(TipoCalzadoOptions.cualquieraId);
      _calzadoFocus.requestFocus();
    } finally {
      _generando = false;
      if (mounted && _cargandoPropuestas) {
        setState(() => _cargandoPropuestas = false);
      }
    }
  }

  /// TASK-157: visor de las cinco propuestas con avance local.
  Future<void> _mostrarPropuestasRemotas() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StyleMateTheme.complementary,
    builder: (_) => _PropuestasRemotasSheet(viewModel: widget.viewModel),
  );

  /// RF-318: vuelve a la ficha P15 sin cambiar la disponibilidad ni generar
  /// un outfit que omita la prenda principal.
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

  Future<void> _elegirFecha() async {
    final actual = widget.viewModel.fecha;
    // Rango amplio: no se imponen límites de fecha inventados por producto.
    final elegida = await showDatePicker(
      context: context,
      initialDate: actual ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      locale: const Locale('es'),
    );
    if (elegida != null && mounted) {
      widget.viewModel.setFecha(elegida);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    // TASK-032/P18: como pestaña del shell no hay flecha: la navegación entre
    // pestañas la hace la NavigationBar. Como ruta apilada sí se muestra con
    // la alineación común de M1–M3 y la etiqueta «Volver».
    final enPestana = VolverAlArmarioScope.of(context) != null;
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: Center(
          // TASK-046: ancho máximo; a 320 dp no desborda.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 32),
              // Los controles táctiles miden al menos 48×48 en Android.
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(materialTapTargetSize: MaterialTapTargetSize.padded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!enPestana)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          button: true,
                          label: 'Volver',
                          excludeSemantics: true,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: IconButton(
                              key: const ValueKey('volver-generar-outfit'),
                              tooltip: 'Volver',
                              icon: const Icon(
                                flutter.Icons.arrow_back,
                                color: StyleMateTheme.primary,
                              ),
                              onPressed: _volver,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 4),
                          const StyleMateHeader(
                            kicker: 'Outfits',
                            title: 'Generar outfit',
                            subtitle: 'Elige la ocasión y el clima. La fecha es opcional.',
                          ),
                          const SizedBox(height: 20),
                          if (viewModel.ancla != null) ...[
                            _franjaAncla(viewModel),
                            const SizedBox(height: 16),
                          ],
                          if (viewModel.anclaNoDisponible)
                            _avisoAnclaNoDisponible()
                          else ...[
                            _avisoClima(),
                            const SizedBox(height: 16),
                            if (viewModel.mostrarEstadoMotor)
                              _estadoInformative(viewModel)
                            else
                              _formulario(viewModel),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// RF-317: franja fija, sin control para quitarla. La foto se resuelve desde
  /// el `Garment` recibido; nunca se guarda en la propuesta ni se inventa.
  Widget _franjaAncla(OutfitGenerationViewModel viewModel) {
    final foto = viewModel.fotoAncla;
    return Semantics(
      container: true,
      label:
          'Prenda fija. Combinando con: ${viewModel.etiquetaAncla ?? 'tu prenda'}',
      child: Container(
        key: const ValueKey<String>('franja-ancla'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 56,
                height: 56,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel:
                      'Foto propia de ${viewModel.etiquetaAncla ?? 'tu prenda'}',
                  cacheWidth: 112,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Prenda fija',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Combinando con: ${viewModel.etiquetaAncla ?? 'tu prenda'}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Estarán en todas las propuestas. No se puede quitar de esta búsqueda.',
                    style: TextStyle(fontSize: 11, color: StyleMateTheme.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// RF-318: aviso legible y única acción posible; no se genera ningún outfit
  /// sin el ancla y no se cambia su disponibilidad automáticamente.
  Widget _avisoAnclaNoDisponible() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-ancla-no-disponible'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              mensajeAnclaNoDisponible,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: StyleMateConstants.buttonHeight,
              child: StyleMateButton(
                key: const ValueKey('ver-estado-prenda'),
                label: 'Ver estado de la prenda',
                onPressed: _verEstadoPrenda,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'No cambiamos su estado automáticamente y no generamos un outfit sin ella.',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avisoClima() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StyleMateTheme.secondary,
        borderRadius: BorderRadius.circular(14),
        border: const Border(
          left: BorderSide(color: StyleMateTheme.primary, width: 4),
        ),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(
              text: 'El clima lo eliges tú. ',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const TextSpan(
              text: 'Puedes pedir una sugerencia con tu ubicación; siempre decides tú. No usamos cámara ni fotos personales.',
              style: TextStyle(
                fontSize: 13,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulario(OutfitGenerationViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Tarjeta(
          titulo: 'Fecha',
          obligatorio: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: '¿Para qué día es? Fecha opcional',
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _elegirFecha,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      viewModel.fecha == null
                          ? 'Elegir fecha'
                          : _fechaVisible(viewModel.fecha),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Si la eliges, aparecerá en el resumen de tu selección. No es obligatoria para continuar.',
                style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _grupoOpcionesConPie(
          titulo: 'Clima',
          grupo: 'Clima',
          opciones: GenerationOptions.climas
              .map(
                (o) => StyleMateOption(
                  id: o.id,
                  label: o.etiqueta,
                  semanticLabel: 'Clima: ${o.etiqueta}',
                ),
              )
              .toList(growable: false),
          seleccion: viewModel.clima,
          onSeleccionar: viewModel.setClima,
          primerFoco: _climaFocus,
          pie: _sugerenciaClima(viewModel),
        ),
        const SizedBox(height: 16),
        _tarjetaAccesorios(viewModel),
        const SizedBox(height: 16),
        _tarjetaCartera(viewModel),
        const SizedBox(height: 16),
        _tarjetaChaqueta(viewModel),
        const SizedBox(height: 16),
        _tarjetaMaquillaje(viewModel),
        const SizedBox(height: 20),
        StyleMateButton(
          label: 'Generar look',
          onPressed: viewModel.puedeContinuar ? viewModel.buscarOpciones : null,
          icon: Icons.auto_awesome,
          expand: true,
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            viewModel.puedeContinuar
                ? 'Listo: puedes buscar opciones con tu selección.'
                : 'Elige un clima para continuar.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
        ),
        _estadoLista(viewModel),
      ],
    );
  }

  /// Pie de la tarjeta «Clima»: permiso bajo demanda, estados y atribución.
  Widget _sugerenciaClima(OutfitGenerationViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            key: const ValueKey('usar-mi-ubicacion'),
            onPressed: viewModel.estadoClima == EstadoClima.consultando
                ? null
                : viewModel.sugerirClimaPorUbicacion,
            icon: const Icon(Icons.location_on_outlined, size: 18),
            label: const Text('Usar mi ubicación'),
          ),
        ),
        if (viewModel.mensajeClima.isNotEmpty) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              viewModel.mensajeClima,
              style: const TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
          ),
        ],
        if (viewModel.estadoClima == EstadoClima.sugerido ||
            viewModel.estadoClima == EstadoClima.manual) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (viewModel.puedeConfirmarSugerencia)
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const ValueKey('confirmar-clima'),
                    onPressed: viewModel.confirmarSugerencia,
                    style: FilledButton.styleFrom(
                      backgroundColor: StyleMateTheme.contrast,
                    ),
                    child: const Text('Confirmar'),
                  ),
                ),
              SizedBox(
                height: 48,
                child: TextButton(
                  key: const ValueKey('cambiar-manualmente'),
                  onPressed: () {
                    viewModel.cambiarManualmente();
                    FocusScope.of(context).requestFocus(_climaFocus);
                  },
                  child: const Text('Cambiar manualmente'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 6),
        const Text(
          'Datos: Open-Meteo',
          style: TextStyle(fontSize: 11, color: StyleMateTheme.muted),
        ),
      ],
    );
  }

  /// RF-404: opciones cerradas del tope de accesorios. Uno es el default
  /// conservador; la usuaria puede pedir hasta tres de roles distintos.
  static const List<GenerationOption> _opcionesMaxAccesorios =
      <GenerationOption>[
        GenerationOption(id: '1', etiqueta: 'Uno'),
        GenerationOption(id: '2', etiqueta: 'Dos'),
        GenerationOption(id: '3', etiqueta: 'Tres'),
      ];

  static int _valorMaxAccesorios(String id) => int.tryParse(id) ?? 1;

  Widget _tarjetaAccesorios(OutfitGenerationViewModel viewModel) {
    return _Tarjeta(
      titulo: 'Accesorios',
      obligatorio: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StyleMateToggleRow(
            titulo: 'Incluir accesorios',
            valor: viewModel.incluirAccesorios,
            onChanged: viewModel.setIncluirAccesorios,
          ),
          if (viewModel.incluirAccesorios) ...[
            const SizedBox(height: 8),
            const Text(
              '¿Cuántos quieres como máximo?',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final opcion in _opcionesMaxAccesorios)
                  StyleMateCatalogChip(
                    value: 'accesorios-max-${opcion.id}',
                    label: opcion.etiqueta,
                    selected:
                        viewModel.maxAccesorios ==
                        _valorMaxAccesorios(opcion.id),
                    onSelected: (_) => viewModel.setMaxAccesorios(
                      _valorMaxAccesorios(opcion.id),
                    ),
                  ),
              ],
            ),
            if (viewModel.incluirAccesorios &&
                viewModel.accesoriosElegibles.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Aún no tienes accesorios en tu armario. Puedes agregarlos después.',
                  style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _tarjetaCartera(OutfitGenerationViewModel viewModel) {
    // DIS (TASK-033): texto nuevo propuesto, sujeto a revisión visual. Solo
    // aparece si el tipo elegido dejó de tener carteras elegibles; el selector
    // sigue ofreciendo «Cualquiera» y no se inventa ninguna pieza.
    final tipoElegido = viewModel.tipoCartera;
    final tiposReales = viewModel.tiposCartera;
    final tipoDisponible = tiposReales.any(
      (opcion) => opcion.id == tipoElegido,
    );
    final sinCarterasDeTipo =
        viewModel.incluirCartera &&
        viewModel.carterasElegibles.isNotEmpty &&
        tipoElegido != null &&
        !tipoDisponible;
    return _Tarjeta(
      titulo: 'Cartera',
      obligatorio: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StyleMateToggleRow(
            titulo: 'Incluir cartera',
            valor: viewModel.incluirCartera,
            onChanged: viewModel.setIncluirCartera,
          ),
          if (viewModel.incluirCartera && viewModel.carterasElegibles.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Aún no tienes carteras en tu armario. Puedes agregarlas después.',
                style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
              ),
            )
          // Sin tipos reales en el inventario, el desplegable solo tendría
          // «Cualquiera»: no aporta opción útil y se oculta. El interruptor
          // independiente permanece visible (RF-306).
          else if (viewModel.incluirCartera && tiposReales.isNotEmpty)
            StyleMateSelect(
              value: tipoDisponible ? tipoElegido : null,
              items: <StyleMateSelectOption>[
                const StyleMateSelectOption(id: '', label: 'Cualquiera'),
                for (final opcion in tiposReales)
                  StyleMateSelectOption(id: opcion.id, label: opcion.etiqueta),
              ],
              label: 'Tipo de cartera (opcional)',
              hint: 'Tipo de cartera',
              onChanged: viewModel.setTipoCartera,
            ),
          if (sinCarterasDeTipo)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'No hay carteras de ese tipo disponibles. Prueba con Cualquiera.',
                key: ValueKey<String>('sin-carteras-de-tipo'),
                style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
              ),
            ),
        ],
      ),
    );
  }

  /// TASK-040: opciones cerradas de la compuerta tri-state. `null` es el
  /// valor por defecto y conserva el comportamiento RF-308 actual; el motor no
  /// cambia en esta fase (F4).
  static const List<GenerationOption> _opcionesChaqueta = <GenerationOption>[
    GenerationOption(id: 'auto', etiqueta: 'Según el clima'),
    GenerationOption(id: 'si', etiqueta: 'Sí, si tengo'),
    GenerationOption(id: 'no', etiqueta: 'No'),
  ];

  static bool? _valorChaqueta(String id) => switch (id) {
    'si' => true,
    'no' => false,
    _ => null,
  };

  static String _idChaqueta(bool? valor) => valor == true
      ? 'si'
      : valor == false
      ? 'no'
      : 'auto';

  static String _etiquetaChaqueta(bool? valor) => _opcionesChaqueta
      .where((opcion) => opcion.id == _idChaqueta(valor))
      .map((opcion) => opcion.etiqueta)
      .first;

  Widget _tarjetaChaqueta(OutfitGenerationViewModel viewModel) {
    final seleccion = _idChaqueta(viewModel.incluirChaqueta);
    return _Tarjeta(
      titulo: 'Chaqueta',
      obligatorio: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opcion in _opcionesChaqueta)
                StyleMateCatalogChip(
                  value: 'chaqueta-opcion-${opcion.id}',
                  label: opcion.etiqueta,
                  semanticsLabel: 'Chaqueta: ${opcion.etiqueta}',
                  selected: seleccion == opcion.id,
                  onSelected: (_) =>
                      viewModel.setIncluirChaqueta(_valorChaqueta(opcion.id)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '«Según el clima» conserva el comportamiento actual. Si eliges '
            '«Sí, si tengo», solo se incluye una chaqueta real y compatible '
            'con tu selección.',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
        ],
      ),
    );
  }

  /// TASK-051/RF-505: mejora opcional e independiente. Nace desactivada y no
  /// cambia accesorio, cartera, chaqueta, clima ni la generación local.
  Widget _tarjetaMaquillaje(OutfitGenerationViewModel viewModel) {
    return _Tarjeta(
      titulo: 'Maquillaje',
      obligatorio: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StyleMateToggleRow(
            key: const ValueKey('incluir-maquillaje'),
            titulo: 'Incluir sugerencia de maquillaje',
            ayuda: 'Opcional. Tu outfit se genera igual sin esta sugerencia.',
            valor: viewModel.incluirMaquillaje,
            onChanged: viewModel.setIncluirMaquillaje,
          ),
          if (viewModel.incluirMaquillaje) ...[
            const SizedBox(height: 8),
            StyleMateToggleRow(
              titulo: 'Usar mis productos de maquillaje',
              ayuda:
                  'Si los tienes registrados, la sugerencia se elige entre '
                  'ellos. Si no, se muestra una guía cromática general.',
              valor: viewModel.usarMaquillajePropio,
              onChanged: viewModel.setUsarMaquillajePropio,
            ),
          ],
        ],
      ),
    );
  }

  Widget _estadoLista(OutfitGenerationViewModel viewModel) {
    if (viewModel.estadoArmario == WardrobeStatus.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Text(
          'Preparando tu selección…',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
        ),
      );
    }
    if (viewModel.estadoArmario == WardrobeStatus.error) {
      // TASK-032: un solo error, una sola acción y paleta blanco/morado/
      // lavanda; el error nunca se pinta de rojo.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StyleMateTheme.secondary,
                borderRadius: BorderRadius.circular(14),
                border: const Border(
                  left: BorderSide(color: StyleMateTheme.primary, width: 4),
                ),
              ),
              child: const Text(
                'No pudimos preparar tu selección. Revisa tu conexión e inténtalo de nuevo.',
                style: TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              key: const ValueKey('reintentar-carga-armario'),
              onPressed: viewModel.reintentarCarga,
              style: OutlinedButton.styleFrom(
                foregroundColor: StyleMateTheme.contrast,
                side: const BorderSide(color: StyleMateTheme.primary),
              ),
              child: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  Widget _estadoInformative(OutfitGenerationViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Tarjeta(
          titulo: 'Tu selección',
          mostrarEtiqueta: false,
          child: Column(
            children: [
              _fila('Fecha', _fechaVisible(viewModel.fecha)),
              _fila(
                'Clima',
                GenerationOptions.etiquetaClima(viewModel.clima ?? ''),
              ),
              _fila(
                'Accesorios',
                viewModel.incluirAccesorios ? 'Incluidos' : 'No incluidos',
              ),
              _fila(
                'Cartera',
                viewModel.incluirCartera ? 'Incluida' : 'No incluida',
              ),
              _fila('Chaqueta', _etiquetaChaqueta(viewModel.incluirChaqueta)),
              _fila('Tipo de calzado', viewModel.etiquetaTipoCalzado),
              if (viewModel.incluirCartera &&
                  viewModel.etiquetaTipoCartera.isNotEmpty)
                _fila('Tipo de cartera', viewModel.etiquetaTipoCartera),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _grupoOpciones(
          titulo: 'Tipo de calzado',
          grupo: 'Calzado',
          opciones: TipoCalzadoOptions.opciones
              .map(
                (o) => StyleMateOption(
                  id: o.id,
                  label: o.etiqueta,
                  semanticLabel: 'Calzado: ${o.etiqueta}',
                ),
              )
              .toList(growable: false),
          seleccion: viewModel.tipoCalzado ?? TipoCalzadoOptions.cualquieraId,
          onSeleccionar: viewModel.setTipoCalzado,
          primerFoco: _calzadoFocus,
          pie: const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Si no hay calzado de ese tipo, te avisaremos para que cambies la preferencia. Sin sustituciones.',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
          ),
        ),
        if (_cargandoPropuestas) ...[
          const SizedBox(height: 12),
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
                    style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        StyleMateButton(
          label: 'Generar look',
          onPressed: viewModel.puedeContinuar ? _generar : null,
          icon: Icons.auto_awesome,
          expand: true,
        ),
        const SizedBox(height: 12),
        StyleMateButton(
          label: 'Editar selección',
          onPressed: viewModel.editarSeleccion,
          variant: StyleMateButtonType.secondary,
          expand: true,
        ),
      ],
    );
  }

  Widget _fila(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 2,
            child: Text(
              etiqueta,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _fechaVisible(DateTime? fecha) {
    if (fecha == null) {
      return 'No indicada';
    }
    final anio = fecha.year.toString().padLeft(4, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final dia = fecha.day.toString().padLeft(2, '0');
    return '$dia/$mes/$anio';
  }

  /// Grupo de opciones de selección única reutilizable (ocasión, clima,
  /// calzado) con pie opcional.
  Widget _grupoOpciones({
    required String titulo,
    required String grupo,
    required List<StyleMateOption> opciones,
    required String? seleccion,
    required ValueChanged<String> onSeleccionar,
    FocusNode? primerFoco,
    Widget? pie,
  }) => _grupoOpcionesConPie(
    titulo: titulo,
    grupo: grupo,
    opciones: opciones,
    seleccion: seleccion,
    onSeleccionar: onSeleccionar,
    primerFoco: primerFoco,
    pie: pie,
  );

  Widget _grupoOpcionesConPie({
    required String titulo,
    required String grupo,
    required List<StyleMateOption> opciones,
    required String? seleccion,
    required ValueChanged<String> onSeleccionar,
    FocusNode? primerFoco,
    Widget? pie,
  }) {
    return StyleMateOptionGroup(
      titulo: titulo,
      grupo: grupo,
      opciones: opciones,
      seleccion: seleccion,
      onSeleccionar: onSeleccionar,
      primerFoco: primerFoco,
      pie: pie,
    );
  }
}

/// Tarjeta reutilizable de la plantilla P18 (misma paleta y border radius).
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.child,
    this.obligatorio = true,
    this.mostrarEtiqueta = true,
  });

  final String titulo;
  final Widget child;
  final bool obligatorio;
  final bool mostrarEtiqueta;

  @override
  Widget build(BuildContext context) {
    return StyleMateFashionBoard(
      padding: const EdgeInsets.all(12),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
                if (mostrarEtiqueta) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: StyleMateStateChip(
                      label: obligatorio ? 'Obligatorio' : 'Opcional',
                      selected: obligatorio,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ],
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
