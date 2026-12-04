import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';

/// P22 — Calendario mensual y semanal (RF-605/606/607/610/611, CP-39/40/42).
///
/// Fechas civiles locales sin desplazamiento UTC: «hoy» y cada celda se leen de
/// componentes `year/month/day`. A 320 dp la celda baja a ≈41×48 dp (decisión
/// ORQ ratificada), compensada con `HitTestBehavior.opaque`, altura 48 y un
/// panel de día a ancho completo; la vista Semana es la alternativa accesible.
class HistoryCalendarScreen extends StatefulWidget {
  const HistoryCalendarScreen({
    super.key,
    required this.viewModel,
    required this.onAbrirDetalle,
    required this.onVerGuardados,
    this.selectorFecha,
  });

  final HistorialViewModel viewModel;
  final void Function(ResumenOutfitHistorial outfit) onAbrirDetalle;
  final VoidCallback onVerGuardados;
  final FechaPicker? selectorFecha;

  @override
  State<HistoryCalendarScreen> createState() => _HistoryCalendarScreenState();
}

class _HistoryCalendarScreenState extends State<HistoryCalendarScreen> {
  int _vista = 0;
  late DateTime _periodo;
  String? _seleccionada;
  String? _avisoLocal;
  final Map<String, VoidCallback> _reintentos = <String, VoidCallback>{};

  static const List<String> _cabeceras = <String>[
    'L',
    'M',
    'X',
    'J',
    'V',
    'S',
    'D',
  ];
  static const List<String> _diasAccesibles = <String>[
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  @override
  void initState() {
    super.initState();
    _periodo = _inicioMes(_hoyEcuador());
  }

  DateTime _inicioMes(DateTime fecha) => DateTime(fecha.year, fecha.month, 1);

  DateTime _inicioSemana(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day - (fecha.weekday - 1));

  void _cambiarPeriodo(int delta) {
    setState(() {
      _periodo = _vista == 0
          ? DateTime(_periodo.year, _periodo.month + delta, 1)
          : DateTime(_periodo.year, _periodo.month, _periodo.day + 7 * delta);
    });
  }

  void _cambiarAnio(int delta) {
    setState(() {
      final dia = _periodo.day.clamp(1, 28).toInt();
      _periodo = DateTime(_periodo.year + delta, _periodo.month, dia);
      if (_vista == 0) _periodo = DateTime(_periodo.year, _periodo.month, 1);
    });
  }

  void _irHoy() {
    final hoy = _hoyEcuador();
    setState(() {
      _periodo = _vista == 0 ? _inicioMes(hoy) : _inicioSemana(hoy);
      _seleccionada = _fecha(hoy);
    });
  }

  String get _rotulo {
    if (_vista == 1) {
      return FechaCivil.rangoSemana(_periodo);
    }
    final mes = FechaCivil.meses[_periodo.month - 1];
    final titulo = mes[0].toUpperCase() + mes.substring(1);
    return '$titulo de ${_periodo.year}';
  }

  String _fecha(DateTime dia) => FechaCivil.aTexto(dia);

  DateTime _hoyEcuador() => hoyEcuador();

  void _seleccionar(DateTime dia) =>
      setState(() => _seleccionada = _fecha(dia));

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    if (vm.estado == EstadoCargaHistorial.error) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HistorialFranja(
              texto: 'No pudimos cargar tu calendario',
              icono: Icons.error_outline,
            ),
            Text(
              vm.mensajeError ?? 'Inténtalo de nuevo.',
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const ValueKey('reintentar-calendario'),
                onPressed: vm.cargar,
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateTheme.primary,
                ),
                child: const Text('Reintentar'),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey<String>('p22-scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Calendario',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              StyleMateCatalogChip(
                value: 'calendario-mes',
                label: 'Mes',
                selected: _vista == 0,
                onSelected: (_) => setState(() {
                  _vista = 0;
                  _periodo = _inicioMes(_periodo);
                }),
              ),
              StyleMateCatalogChip(
                value: 'calendario-semana',
                label: 'Semana',
                selected: _vista == 1,
                onSelected: (_) => setState(() {
                  _vista = 1;
                  _periodo = _inicioSemana(_periodo);
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _navegacion(),
          const SizedBox(height: 12),
          if (vm.estado == EstadoCargaHistorial.cargando &&
              vm.outfits.isEmpty) ...[
            Semantics(
              liveRegion: true,
              label: 'Estamos cargando tu calendario…',
              child: const Text(
                'Estamos cargando tu calendario…',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ] else ...[
            _cuadricula(),
            const SizedBox(height: 12),
            _leyenda(),
            const SizedBox(height: 12),
            _panelDelDia(),
          ],
        ],
      ),
    );
  }

  Widget _navegacion() {
    final anterior = _vista == 0 ? 'Mes anterior' : 'Semana anterior';
    final siguiente = _vista == 0 ? 'Mes siguiente' : 'Semana siguiente';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: anterior,
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey('calendario-anterior'),
                  tooltip: anterior,
                  icon: const Icon(
                    Icons.chevron_left,
                    color: StyleMateTheme.primary,
                  ),
                  onPressed: () => _cambiarPeriodo(-1),
                ),
              ),
            ),
            Expanded(
              child: Text(
                _rotulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                  height: 1.3,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: siguiente,
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey('calendario-siguiente'),
                  tooltip: siguiente,
                  icon: const Icon(
                    Icons.chevron_right,
                    color: StyleMateTheme.primary,
                  ),
                  onPressed: () => _cambiarPeriodo(1),
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            _botonCompacto('Hoy', _irHoy),
            _botonCompacto('Año anterior', () => _cambiarAnio(-1)),
            _botonCompacto('Año siguiente', () => _cambiarAnio(1)),
          ],
        ),
      ],
    );
  }

  Widget _botonCompacto(String texto, VoidCallback onPressed) => SizedBox(
    height: 48,
    child: TextButton(onPressed: onPressed, child: Text(texto)),
  );

  Widget _cabeceraSemana() => Row(
    children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: Semantics(
            label: _diasAccesibles[i],
            child: Container(
              height: 28,
              alignment: Alignment.center,
              child: Text(
                _cabeceras[i],
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.muted,
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _cuadricula() {
    if (_vista == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 7; i++)
            _celda(
              DateTime(_periodo.year, _periodo.month, _periodo.day + i),
              semanal: true,
            ),
        ],
      );
    }
    final primero = DateTime(_periodo.year, _periodo.month, 1);
    final total = DateTime(_periodo.year, _periodo.month + 1, 0).day;
    final huecos = primero.weekday - 1;
    final celdas = <Widget>[];
    for (var i = 0; i < huecos; i++) {
      celdas.add(const Expanded(child: SizedBox(height: 48)));
    }
    for (var dia = 1; dia <= total; dia++) {
      celdas.add(
        Expanded(child: _celda(DateTime(_periodo.year, _periodo.month, dia))),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cabeceraSemana(),
        const SizedBox(height: 4),
        for (var fila = 0; fila < (huecos + total + 6) ~/ 7; fila++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                if (fila * 7 + col < celdas.length)
                  celdas[fila * 7 + col]
                else
                  const Expanded(child: SizedBox(height: 48)),
            ],
          ),
      ],
    );
  }

  Widget _celda(DateTime dia, {bool semanal = false}) {
    final texto = _fecha(dia);
    final entradas =
        widget.viewModel.entradasPorDia[texto] ?? const <EntradaCalendario>[];
    final planes = entradas
        .where((e) => e.tipo == TipoEntradaCalendario.plan)
        .length;
    final usos = entradas
        .where((e) => e.tipo == TipoEntradaCalendario.uso)
        .length;
    final hoy = FechaCivil.aTexto(_hoyEcuador());
    final esHoy = texto == hoy;
    final seleccionada = texto == _seleccionada;
    final borde = seleccionada || esHoy
        ? Border.all(color: StyleMateTheme.primary, width: 2)
        : Border.all(color: StyleMateTheme.line);
    final etiqueta = entradas.isEmpty
        ? 'Sin eventos'
        : planes > 0 && usos > 0
        ? 'Planificado $planes, usado $usos'
        : planes > 0
        ? 'Planificado, $planes outfits'
        : 'Usado, $usos outfits';
    final contenido = Row(
      mainAxisAlignment: semanal
          ? MainAxisAlignment.start
          : MainAxisAlignment.center,
      children: [
        if (semanal) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: Text(
              '${dia.day} de ${FechaCivil.meses[dia.month - 1]}',
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
        ],
        if (!semanal)
          Text(
            '${dia.day}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
        const SizedBox(width: 4),
        IndicadorCalendario(planificados: planes, usados: usos),
      ],
    );
    return Semantics(
      button: true,
      selected: seleccionada,
      label: '${FechaCivil.legible(texto)}. $etiqueta',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        key: ValueKey<String>('celda-$texto'),
        onTap: () => _seleccionar(dia),
        child: Container(
          height: 48,
          margin: semanal ? const EdgeInsets.only(bottom: 6) : EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: semanal ? Alignment.centerLeft : Alignment.center,
          decoration: BoxDecoration(
            color: seleccionada
                ? StyleMateTheme.secondary
                : StyleMateTheme.complementary,
            borderRadius: BorderRadius.circular(semanal ? 12 : 8),
            border: borde,
          ),
          child: semanal
              ? contenido
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [contenido],
                ),
        ),
      ),
    );
  }

  Widget _leyenda() {
    return Semantics(
      container: true,
      label:
          'Leyenda: ○ Planificado; ✓ Usado; □ Sin eventos; '
          'Ambos = ○+✓; Hoy; Ecuador.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _entradaLeyenda(
                '○ Planificado',
                IndicadorCalendario(planificados: 1, usados: 0),
              ),
              _entradaLeyenda(
                '✓ Usado',
                IndicadorCalendario(planificados: 0, usados: 1),
              ),
              _entradaLeyenda(
                '□ Sin eventos',
                const SizedBox(width: 9, height: 9),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Las fechas se muestran según tu dispositivo.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _entradaLeyenda(String texto, Widget glifo) => Semantics(
    container: true,
    label: texto,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        glifo,
        const SizedBox(width: 4),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 11,
            color: StyleMateTheme.muted,
            height: 1.3,
          ),
        ),
      ],
    ),
  );

  void _abrirDetalle(String outfitId) {
    final encontrado = widget.viewModel.outfits.where(
      (outfit) => outfit.id == outfitId,
    );
    final outfit = encontrado.isEmpty
        ? ResumenOutfitHistorial(id: outfitId, estado: EstadoHistorial.guardado)
        : encontrado.first;
    widget.onAbrirDetalle(outfit);
  }

  String _nuevaSolicitud() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _moverPlan(EntradaCalendario entrada, {DateTime? fecha}) async {
    if (entrada.planId == null || entrada.planId!.isEmpty) {
      return;
    }
    final hoy = _hoyEcuador();
    final elegida =
        fecha ??
        await pedirFechaPlan(
          context: context,
          hoy: hoy,
          fechaInicial:
              FechaCivil.desdeTexto(entrada.fecha) ??
              FechaCivil.siguienteDia(hoy),
          picker: widget.selectorFecha,
        );
    if (elegida == null || !mounted) {
      return;
    }
    final civil = FechaCivil.aTexto(elegida);
    final solicitud = fecha == null ? _nuevaSolicitud() : _solicitudDe(entrada);
    final clave = 'mover:$solicitud';
    _reintentos[clave] = () => _moverPlan(entrada, fecha: elegida);
    await widget.viewModel.moverPlan(
      planId: entrada.planId!,
      fecha: civil,
      hoy: FechaCivil.aTexto(hoy),
      solicitudId: solicitud,
    );
  }

  Future<void> _planificarOutfit(String outfitId) async {
    if (outfitId.trim().isEmpty) return;
    final hoy = _hoyEcuador();
    final elegida = await pedirFechaPlan(
      context: context,
      hoy: hoy,
      picker: widget.selectorFecha,
    );
    if (elegida == null || !mounted) return;
    final civil = FechaCivil.aTexto(elegida);
    if (!FechaCivil.desdeTexto(civil)!.isAfter(hoy)) return;
    final solicitud = _nuevaSolicitud();
    _reintentos['plan:$solicitud'] = () => _crearPlanConfirmado(
      outfitId,
      civil,
      FechaCivil.aTexto(hoy),
      solicitud,
    );
    await _crearPlanConfirmado(
      outfitId,
      civil,
      FechaCivil.aTexto(hoy),
      solicitud,
    );
  }

  Future<void> _crearPlanConfirmado(
    String outfitId,
    String fecha,
    String hoy,
    String solicitud,
  ) async {
    _avisoLocal = null;
    await widget.viewModel.crearPlan(
      outfitId: outfitId,
      fecha: fecha,
      hoy: hoy,
      solicitudId: solicitud,
    );
  }

  Future<void> _cancelarPlan(EntradaCalendario entrada) async {
    if (entrada.planId == null || entrada.planId!.isEmpty) {
      return;
    }
    final confirmado = await confirmarAccionHistorial(
      context: context,
      titulo: 'Cancelar planificación',
      contenido:
          'Se quita la planificación del '
          '${FechaCivil.legible(entrada.fecha)}. El outfit guardado y sus usos '
          'no cambian.',
      etiquetaCancelar: 'Conservar',
      etiquetaConfirmar: 'Cancelar planificación',
      claveDialogo: 'dialogo-cancelar-plan',
      claveCancelar: 'cancelar-plan-conservar',
      claveConfirmar: 'cancelar-plan-confirmar',
    );
    if (!confirmado || !mounted) {
      return;
    }
    final solicitud = _nuevaSolicitud();
    final clave = 'cancelar:$solicitud';
    _reintentos[clave] = () =>
        _cancelarPlanConfirmado(entrada, solicitud, clave);
    await _cancelarPlanConfirmado(entrada, solicitud, clave);
  }

  Future<void> _cancelarPlanConfirmado(
    EntradaCalendario entrada,
    String solicitud,
    String clave,
  ) async {
    await widget.viewModel.cancelarPlan(
      planId: entrada.planId!,
      solicitudId: solicitud,
    );
  }

  Future<void> _corregirUso(
    EntradaCalendario entrada, {
    DateTime? fecha,
  }) async {
    if (entrada.eventoId == null || entrada.eventoId!.isEmpty) {
      return;
    }
    final hoy = _hoyEcuador();
    final elegida =
        fecha ??
        await pedirFechaUso(
          context: context,
          hoy: hoy,
          picker: widget.selectorFecha,
        );
    if (elegida == null || !mounted) {
      return;
    }
    final civil = FechaCivil.aTexto(elegida);
    if (FechaCivil.esFutura(civil, hoy: hoy)) {
      setState(() => _avisoLocal = HistoryMessages.fechaFutura);
      return;
    }
    _avisoLocal = null;
    final clave = 'corregir:${entrada.eventoId}';
    _reintentos[clave] = () => _corregirUso(entrada, fecha: elegida);
    await widget.viewModel.corregirUso(
      eventoId: entrada.eventoId!,
      fechaUso: civil,
      hoy: FechaCivil.aTexto(hoy),
    );
  }

  Future<void> _deshacerUso(EntradaCalendario entrada) async {
    if (entrada.eventoId == null || entrada.eventoId!.isEmpty) {
      return;
    }
    final confirmado = await confirmarAccionHistorial(
      context: context,
      titulo: '¿Deshacer este uso?',
      contenido:
          'Se eliminará este registro y tus estadísticas se '
          'recalcularán. El outfit guardado no cambia.',
      etiquetaCancelar: 'Conservar',
      etiquetaConfirmar: 'Deshacer uso',
      claveDialogo: 'dialogo-deshacer-uso',
      claveCancelar: 'deshacer-uso-conservar',
      claveConfirmar: 'deshacer-uso-confirmar',
    );
    if (!confirmado || !mounted) {
      return;
    }
    final clave = 'deshacer:${entrada.eventoId}';
    _reintentos[clave] = () => widget.viewModel.deshacerUso(entrada.eventoId!);
    await widget.viewModel.deshacerUso(entrada.eventoId!);
  }

  String _solicitudDe(EntradaCalendario entrada) =>
      'reintento-${entrada.planId ?? entrada.eventoId ?? ''}';

  Widget _panelDelDia() {
    final fecha = _seleccionada;
    if (fecha == null) {
      return const SizedBox.shrink();
    }
    final entradas =
        widget.viewModel.entradasPorDia[fecha] ?? const <EntradaCalendario>[];
    final vm = widget.viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          'Outfits del ${FechaCivil.legible(fecha)}',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        const SizedBox(height: 8),
        if (_avisoLocal != null)
          HistorialFranja(texto: _avisoLocal!, icono: Icons.event_busy),
        if (vm.avisoRepeticion != null)
          HistorialFranja(
            texto: vm.avisoRepeticion!,
            icono: Icons.history,
            etiquetaAccion: 'Entendido',
            onAccion: vm.descartarAvisoRepeticion,
          ),
        if (vm.aviso != null && entradas.isNotEmpty)
          HistorialFranja(
            texto: vm.aviso!,
            icono: Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: vm.descartarAviso,
          ),
        if (entradas.isEmpty)
          _diaVacio()
        else
          for (final entrada in entradas) _fila(entrada),
      ],
    );
  }

  Widget _diaVacio() {
    return Container(
      key: const ValueKey<String>('dia-sin-datos'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StyleMateTheme.secondary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'No tienes planes ni usos para este día.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          HistorialFilaBoton(
            clave: 'ver-guardados-dia',
            etiqueta: 'Ver mis outfits guardados',
            icono: Icons.bookmark_border,
            onPressed: widget.onVerGuardados,
          ),
        ],
      ),
    );
  }

  Widget _fila(EntradaCalendario entrada) {
    final vm = widget.viewModel;
    final esPlan = entrada.tipo == TipoEntradaCalendario.plan;
    final clave = esPlan
        ? 'plan:${entrada.planId ?? entrada.outfitId}'
        : 'uso:${entrada.eventoId ?? entrada.outfitId}';
    final miniaturas = entrada.miniaturaIds.take(3).toList(growable: false);
    return Semantics(
      container: true,
      label:
          '${esPlan ? 'Planificado' : 'Usado'} el '
          '${FechaCivil.legible(entrada.fecha)}.',
      child: Container(
        key: ValueKey<String>(
          'fila-dia-${esPlan ? 'plan' : 'uso'}-${entrada.outfitId}',
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final id in miniaturas) ...[
                  HistorialMiniatura(
                    foto: vm.fotoDe(id),
                    etiqueta: 'Foto de ${vm.etiquetaDe(id)}',
                    tamano: 28,
                    disponible: vm.sigueDisponible(id),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    esPlan ? 'Planificado' : 'Usado',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: esPlan
                          ? StyleMateTheme.primary
                          : StyleMateTheme.contrast,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            HistorialFilaBoton(
              clave: 'ver-detalle-dia-${entrada.outfitId}',
              etiqueta: 'Ver detalle',
              icono: Icons.chevron_right,
              onPressed: () => _abrirDetalle(entrada.outfitId),
            ),
            if (esPlan && entrada.planId != null) ...[
              HistorialFilaBoton(
                clave: 'mover-plan-${entrada.planId}',
                etiqueta: 'Mover fecha',
                icono: Icons.calendar_month,
                onPressed: () => _moverPlan(entrada),
              ),
              HistorialFilaBoton(
                clave: 'cancelar-plan-${entrada.planId}',
                etiqueta: 'Cancelar planificación',
                icono: Icons.event_busy,
                onPressed: () => _cancelarPlan(entrada),
              ),
            ],
            if (!esPlan)
              HistorialFilaBoton(
                clave:
                    'planificar-otra-${entrada.outfitId}-${entrada.eventoId}',
                etiqueta: 'Crear planificación',
                icono: Icons.add_circle_outline,
                onPressed: () => _planificarOutfit(entrada.outfitId),
              ),
            if (!esPlan && entrada.eventoId != null) ...[
              HistorialFilaBoton(
                clave: 'corregir-uso-${entrada.eventoId}',
                etiqueta: 'Corregir fecha de uso',
                icono: Icons.edit_calendar,
                onPressed: () => _corregirUso(entrada),
              ),
              HistorialFilaBoton(
                clave: 'deshacer-uso-${entrada.eventoId}',
                etiqueta: 'Deshacer uso',
                icono: Icons.undo,
                onPressed: () => _deshacerUso(entrada),
              ),
            ],
            if (esPlan && entrada.planId == null)
              const Text(
                'La planificación no trae identificador; puedes ver el detalle '
                'o crear una nueva desde el calendario.',
                style: TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.muted,
                  height: 1.3,
                ),
              ),
            if (!esPlan && entrada.eventoId == null)
              const Text(
                'Este uso no trae identificador; abre el detalle para '
                'corregirlo o deshacerlo.',
                style: TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.muted,
                  height: 1.3,
                ),
              ),
            if (vm.claveConError != null &&
                _corresponde(vm.claveConError!, entrada, clave))
              HistorialFranja(
                texto:
                    vm.mensajeErrorAccion ?? 'No pudimos completar la acción.',
                icono: Icons.error_outline,
                etiquetaAccion: 'Reintentar',
                onAccion: () => _reintentos[vm.claveConError]?.call(),
              ),
          ],
        ),
      ),
    );
  }

  bool _corresponde(
    String claveError,
    EntradaCalendario entrada,
    String clave,
  ) {
    if (claveError == clave) {
      return true;
    }
    return claveError.startsWith('corregir:') &&
        entrada.eventoId != null &&
        claveError == 'corregir:${entrada.eventoId}';
  }
}
