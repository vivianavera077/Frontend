import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';

/// P22 — Calendario mensual y semanal (RF-605/606/607/610/611, CP-39/40/42).
///
/// Fechas civiles locales sin desplazamiento UTC: «hoy» y cada celda se leen de
/// componentes `year/month/day`. El área táctil de cada celda conserva 48 dp de
/// alto y el ancho máximo disponible por columna (decisión ORQ ratificada),
/// mientras el cuadro visual se limita a 34×34 dp y queda separado del resto;
/// la vista Semana sigue siendo la alternativa accesible.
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
                color: StyleMateColors.oldMoneyText,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const ValueKey('reintentar-calendario'),
                onPressed: vm.cargar,
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateColors.oldMoneyText,
                  foregroundColor: StyleMateColors.oldMoneyCream,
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
              fontFamily: StyleMateTypography.fontDisplay,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: StyleMateColors.oldMoneyText,
            ),
          ),
          const SizedBox(height: 8),
          HistorialVistaSelector(
            vista: _vista,
            onCambiar: (vista) => setState(() {
              _vista = vista;
              _periodo = vista == 0
                  ? _inicioMes(_periodo)
                  : _inicioSemana(_periodo);
            }),
          ),
          const SizedBox(height: 10),
          // TASK-129: flecha, mes y días comparten un único recuadro.
          Container(
            key: const ValueKey<String>('calendario-marco'),
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
            decoration: BoxDecoration(
              color: StyleMateColors.oldMoneyCream,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: StyleMateColors.oldMoneyLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _navegacion(),
                const SizedBox(height: 6),
                if (vm.estado == EstadoCargaHistorial.cargando &&
                    vm.outfits.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Semantics(
                      liveRegion: true,
                      label: 'Estamos cargando tu calendario…',
                      child: const Text(
                        'Estamos cargando tu calendario…',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: StyleMateColors.oldMoneyText,
                        ),
                      ),
                    ),
                  )
                else
                  _cuadricula(),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _leyenda(),
          const SizedBox(height: 12),
          _panelDelDia(),
        ],
      ),
    );
  }

  Widget _navegacion() {
    final anterior = _vista == 0 ? 'Mes anterior' : 'Semana anterior';
    final siguiente = _vista == 0 ? 'Mes siguiente' : 'Semana siguiente';
    return Row(
      children: [
        Semantics(
          button: true,
          label: anterior,
          child: IconButton(
            key: const ValueKey('calendario-anterior'),
            tooltip: anterior,
            iconSize: 20,
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(
              Icons.chevron_left,
              color: StyleMateColors.oldMoneyText,
            ),
            onPressed: () => _cambiarPeriodo(-1),
          ),
        ),
        Expanded(
          child: Text(
            _rotulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              color: StyleMateColors.oldMoneyText,
              height: 1.25,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: siguiente,
          child: IconButton(
            key: const ValueKey('calendario-siguiente'),
            tooltip: siguiente,
            iconSize: 20,
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(
              Icons.chevron_right,
              color: StyleMateColors.oldMoneyText,
            ),
            onPressed: () => _cambiarPeriodo(1),
          ),
        ),
      ],
    );
  }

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
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  color: StyleMateColors.oldMoneyMuted,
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
    final tieneEventos = entradas.isNotEmpty;
    // TASK-183: el contorno distingue «sin eventos»; selección en dorado y
    // «hoy» en oscuro, sin depender solo del color (la semántica lo detalla).
    final borde = seleccionada
        ? Border.all(color: StyleMateColors.oldMoneyGold, width: 1.6)
        : esHoy
        ? Border.all(color: StyleMateColors.oldMoneyText, width: 1.4)
        : Border.all(color: StyleMateColors.oldMoneyLine);
    final etiqueta = entradas.isEmpty
        ? 'Sin eventos'
        : planes > 0 && usos > 0
        ? 'Planificado $planes, usado $usos'
        : planes > 0
        ? 'Planificado, $planes outfits'
        : 'Usado, $usos outfits';

    if (semanal) {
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
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: seleccionada
                  ? StyleMateColors.oldMoneyGoldSoft
                  : tieneEventos
                  ? StyleMateColors.oldMoneyCream
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: borde,
            ),
            child: Row(
              children: [
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: Text(
                    '${dia.day} de ${FechaCivil.meses[dia.month - 1]}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StyleMateColors.oldMoneyText,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IndicadorCalendario(planificados: planes, usados: usos),
              ],
            ),
          ),
        ),
      );
    }

    // Mes: el área táctil conserva 48 dp de alto y todo el ancho de la
    // columna; el cuadro visual (máx. 28×28) se centra con separación.
    return Semantics(
      button: true,
      selected: seleccionada,
      label: '${FechaCivil.legible(texto)}. $etiqueta',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        key: ValueKey<String>('celda-$texto'),
        onTap: () => _seleccionar(dia),
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final lado = constraints.maxWidth > 28
                      ? 28.0
                      : constraints.maxWidth;
                  return Container(
                    key: ValueKey<String>('cuadro-$texto'),
                    width: lado,
                    height: lado,
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      color: seleccionada
                          ? StyleMateColors.oldMoneyGoldSoft
                          : tieneEventos
                          ? StyleMateColors.oldMoneyCream
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: borde,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${dia.day}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: esHoy
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              height: 1.1,
                              color: StyleMateColors.oldMoneyText,
                            ),
                          ),
                          const SizedBox(height: 1),
                          IndicadorCalendario(
                            planificados: planes,
                            usados: usos,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _leyenda() {
    return Semantics(
      container: true,
      label:
          'Leyenda: círculo dorado, Planificado; círculo oscuro, Usado; '
          'círculo con contorno, Sin eventos.',
      child: Container(
        key: const ValueKey<String>('calendario-leyenda'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StyleMateColors.oldMoneyLine),
        ),
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _entradaLeyenda(
              'Planificado',
              IndicadorCalendario(planificados: 1, usados: 0),
            ),
            _entradaLeyenda(
              'Usado',
              IndicadorCalendario(planificados: 0, usados: 1),
            ),
            _entradaLeyenda(
              'Sin eventos',
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: StyleMateColors.oldMoneyMuted,
                    width: 1.3,
                  ),
                ),
              ),
            ),
          ],
        ),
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
        const SizedBox(width: 6),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 11.5,
            letterSpacing: 0.15,
            color: StyleMateColors.oldMoneyMuted,
            height: 1.3,
          ),
        ),
      ],
    ),
  );

  String _nuevaSolicitud() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _moverPlan(EntradaCalendario entrada, {DateTime? fecha}) async {
    if (entrada.planId == null || entrada.planId!.isEmpty) {
      return;
    }
    final hoy = _hoyEcuador();
    DateTime? elegida = fecha;
    if (elegida == null) {
      // TASK-209: límite real del backend; si falla, el selector abre normal.
      final limite = await LimitePlanificacion.consultar(
        widget.viewModel.service,
        entrada.outfitId,
      );
      if (!mounted) {
        return;
      }
      elegida = await pedirFechaPlan(
        context: context,
        hoy: hoy,
        fechaInicial:
            FechaCivil.desdeTexto(entrada.fecha) ??
            FechaCivil.siguienteDia(hoy),
        primeraFecha: limite?.primeraFecha,
        umbralDias: limite?.umbralDias,
        picker: widget.selectorFecha,
      );
    }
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
    // TASK-209: límite real del backend; si falla, el selector abre normal.
    final limite = await LimitePlanificacion.consultar(
      widget.viewModel.service,
      outfitId,
    );
    if (!mounted) return;
    final elegida = await pedirFechaPlan(
      context: context,
      hoy: hoy,
      primeraFecha: limite?.primeraFecha,
      umbralDias: limite?.umbralDias,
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
            fontFamily: StyleMateTypography.fontDisplay,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: StyleMateColors.oldMoneyText,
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
            compacta: true,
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StyleMateColors.oldMoneyCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StyleMateColors.oldMoneyLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'No tienes planes ni usos para este día.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: StyleMateColors.oldMoneyText,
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
    // TASK-129: el día planificado muestra todas las prendas del outfit. El
    // listado de outfits conserva la instantánea completa; la entrada del
    // calendario solo trae una muestra.
    final encontrados = vm.outfits.where(
      (outfit) => outfit.id == entrada.outfitId,
    );
    final idsPrenda = esPlan && encontrados.isNotEmpty
        ? encontrados.first.miniaturaIds
        : entrada.miniaturaIds;
    final miniaturas = esPlan
        ? idsPrenda.toList(growable: false)
        : idsPrenda.take(3).toList(growable: false);
    final fechaLegible = FechaCivil.legible(entrada.fecha);
    return Semantics(
      container: true,
      label: esPlan
          ? 'Planificado el $fechaLegible.'
          : 'Usaste este outfit el $fechaLegible.',
      child: Container(
        key: ValueKey<String>(
          'fila-dia-${esPlan ? 'plan' : 'uso'}-${entrada.outfitId}',
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateColors.oldMoneyLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // TASK-206: el uso real se informa arriba con su fecha, sin
            // acciones: no hace falta pulsar «Entendido».
            if (!esPlan)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Usaste este outfit el $fechaLegible.',
                  key: ValueKey<String>(
                    'mensaje-uso-${entrada.eventoId ?? entrada.outfitId}',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateColors.oldMoneyText,
                    height: 1.4,
                  ),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final id in miniaturas)
                        HistorialMiniatura(
                          foto: vm.fotoDe(id),
                          etiqueta: 'Foto de ${vm.etiquetaDe(id)}',
                          tamano: 28,
                          disponible: vm.sigueDisponible(id),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  esPlan ? 'Planificado' : 'Usado',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: esPlan
                        ? StyleMateColors.oldMoneyGold
                        : StyleMateColors.oldMoneyText,
                    height: 1.3,
                  ),
                ),
              ],
            ),
            // TASK-183/TASK-206: «Ver look ↗» reutiliza la acción real que abre
            // el detalle; se mantiene en planificados y se retira en usados,
            // donde solo se informa la fecha real del uso.
            if (esPlan && encontrados.isNotEmpty)
              HistorialFilaBoton(
                clave: 'ver-look-plan-${entrada.planId ?? entrada.outfitId}',
                etiqueta: 'Ver look ↗',
                icono: Icons.north_east,
                onPressed: () => widget.onAbrirDetalle(encontrados.first),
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
                  color: StyleMateColors.oldMoneyMuted,
                  height: 1.3,
                ),
              ),
            if (!esPlan && entrada.eventoId == null)
              const Text(
                'Este uso no trae identificador; abre el detalle para '
                'corregirlo o deshacerlo.',
                style: TextStyle(
                  fontSize: 11,
                  color: StyleMateColors.oldMoneyMuted,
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
