// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/widgets/stats_charts.dart';
import 'package:stylemate/features/stats/widgets/stats_widgets.dart';

/// P23 — Estadísticas del dashboard (RF-701…RF-707).
///
/// TASK-185: presentación Old Money con dos segmentos internos. «Resumen»
/// muestra los KPI del armario y el gráfico diario; «Uso» conserva el detalle
/// (rotación, prendas, glosario). No cambia consultas, filtros ni acciones.
class EstadisticasTab extends StatefulWidget {
  const EstadisticasTab({
    super.key,
    required this.viewModel,
    this.fotoDe,
    this.etiquetaDe,
    this.onVerGuardados,
  });

  final EstadisticasViewModel viewModel;

  final String? Function(String garmentId)? fotoDe;
  final String Function(String garmentId)? etiquetaDe;

  final VoidCallback? onVerGuardados;

  @override
  State<EstadisticasTab> createState() => _EstadisticasTabState();
}

class _EstadisticasTabState extends State<EstadisticasTab> {
  /// 0 = Resumen (por defecto), 1 = Uso.
  int _segmento = 0;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onCambio);
    widget.viewModel.cargar();
  }

  void _onCambio() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onCambio);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return StyleMateScreen(
      appBar: null,
      // TASK-144: la pestaña ya vive bajo la cabecera de Historial; sin margen
      // superior extra el encabezado y su contenido quedan más arriba.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cabecera(vm),
          const SizedBox(height: 8),
          _filtros(vm),
          const SizedBox(height: 8),
          Text(
            vm.periodoVisible,
            key: const ValueKey<String>('stats-periodo'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: StyleMateColors.oldMoneyMuted,
              height: 1.3,
            ),
          ),
          if (vm.mensajeValidacion != null) ...[
            const SizedBox(height: 8),
            KeyedSubtree(
              key: const ValueKey<String>('stats-validacion'),
              child: HistorialFranja(
                texto: vm.mensajeValidacion!,
                icono: flutter.Icons.info_outline,
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (vm.estado == EstadoCargaEstadisticas.cargando)
            KeyedSubtree(
              key: const ValueKey<String>('stats-cargando'),
              child: StyleMateLoading(message: 'Preparando tus estadísticas…'),
            )
          else if (vm.estado == EstadoCargaEstadisticas.error) ...[
            KeyedSubtree(
              key: const ValueKey<String>('stats-error'),
              child: _error(vm),
            ),
            // Un error de refresco no borra las cifras ya cargadas: se
            // muestran como «Datos anteriores» y el reintento conserva el
            // filtro. Sin datos previos no se pinta ninguna cifra.
            if (vm.datosAnteriores && vm.snapshot != null) ...[
              const SizedBox(height: 12),
              _contenido(vm, vm.snapshot),
            ],
          ] else
            _contenido(vm, vm.snapshot),
        ],
      ),
    );
  }

  Widget _cabecera(EstadisticasViewModel vm) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Estadísticas',
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1.25,
              ),
            ),
          ),
          Flexible(
            child: HistorialFilaBoton(
              etiqueta: vm.refrescando ? 'Actualizando…' : 'Actualizar',
              icono: flutter.Icons.refresh,
              onPressed: vm.refrescando ? null : vm.actualizar,
              habilitado: !vm.refrescando,
              clave: 'stats-actualizar',
            ),
          ),
        ],
      ),
      const SizedBox(height: 2),
      Text(
        vm.actualizadoTexto,
        key: const ValueKey<String>('stats-actualizado'),
        style: const TextStyle(
          fontSize: 11,
          color: StyleMateColors.oldMoneyMuted,
          height: 1.3,
        ),
      ),
    ],
  );

  Widget _filtros(EstadisticasViewModel vm) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _selectorPeriodo(vm),
      if (vm.editandoPersonalizado) ...[
        const SizedBox(height: 8),
        _rangoPersonalizado(vm),
      ],
    ],
  );

  /// TASK-130: botones compactos. Si las cuatro etiquetas caben en una línea se
  /// muestran juntas; si no, 7/30/90 arriba y «Personalizado» debajo.
  Widget _selectorPeriodo(EstadisticasViewModel vm) {
    final opciones =
        <({String clave, String etiqueta, TipoPeriodoStats? tipo})>[
          (clave: 'stats-7', etiqueta: '7 días', tipo: TipoPeriodoStats.siete),
          (
            clave: 'stats-30',
            etiqueta: '30 días',
            tipo: TipoPeriodoStats.treinta,
          ),
          (
            clave: 'stats-90',
            etiqueta: '90 días',
            tipo: TipoPeriodoStats.noventa,
          ),
          (clave: 'stats-personalizado', etiqueta: 'Personalizado', tipo: null),
        ];

    Widget boton(({String clave, String etiqueta, TipoPeriodoStats? tipo}) o) {
      final seleccionado = o.tipo == null
          ? vm.esPersonalizado
          : vm.tipo == o.tipo;
      return HistorialSegmento(
        clave: o.clave,
        etiqueta: o.etiqueta,
        seleccionado: seleccionado,
        onTap: () {
          if (o.tipo == null) {
            vm.seleccionarPersonalizado();
          } else {
            vm.seleccionarPreset(o.tipo!);
          }
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final anchoNecesario =
            opciones.fold<double>(
              0,
              (suma, opcion) =>
                  suma + _anchoEtiqueta(context, opcion.etiqueta) + 16,
            ) +
            3 * 6;
        if (anchoNecesario <= constraints.maxWidth) {
          return Row(
            children: [
              for (var i = 0; i < opciones.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: boton(opciones[i])),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: boton(opciones[i])),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(children: [Expanded(child: boton(opciones[3]))]),
          ],
        );
      },
    );
  }

  double _anchoEtiqueta(BuildContext context, String texto) {
    final painter = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.width;
  }

  Widget _rangoPersonalizado(EstadisticasViewModel vm) {
    final hoyLocal = FechaCivil.desdeTexto(vm.hoy) ?? FechaCivil.hoy();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _botonFecha(
          clave: 'stats-desde',
          etiqueta: 'Desde',
          valor: vm.desdePersonalizado,
          hoyLocal: hoyLocal,
          alElegir: vm.cambiarDesde,
        ),
        const SizedBox(height: 8),
        _botonFecha(
          clave: 'stats-hasta',
          etiqueta: 'Hasta',
          valor: vm.hastaPersonalizado,
          hoyLocal: hoyLocal,
          alElegir: vm.cambiarHasta,
        ),
        const SizedBox(height: 8),
        StyleMateButton(
          key: const ValueKey<String>('stats-aplicar'),
          label: 'Aplicar',
          icon: flutter.Icons.check,
          onPressed: vm.puedeAplicar ? vm.aplicarPersonalizado : null,
        ),
      ],
    );
  }

  Widget _botonFecha({
    required String clave,
    required String etiqueta,
    required String valor,
    required DateTime hoyLocal,
    required void Function(String) alElegir,
  }) {
    final visible = valor.isEmpty ? 'elige una fecha' : StatsFecha.corta(valor);
    return Semantics(
      button: true,
      label: '$etiqueta: $visible',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: InkWell(
          key: ValueKey<String>(clave),
          onTap: () async {
            final elegida = await showDatePicker(
              context: context,
              initialDate: FechaCivil.desdeTexto(valor) ?? hoyLocal,
              firstDate: DateTime(hoyLocal.year - 2),
              lastDate: hoyLocal,
              locale: const Locale('es'),
            );
            if (elegida != null && mounted) {
              alElegir(FechaCivil.aTexto(elegida));
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: StyleMateColors.oldMoneyCream,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StyleMateColors.oldMoneyGold),
            ),
            child: Text(
              '$etiqueta: $visible',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StyleMateColors.oldMoneyText,
                height: 1.3,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _error(EstadisticasViewModel vm) => StyleMateErrorState(
    message: vm.mensajeError ?? 'No pudimos cargar tus estadísticas.',
    onRetry: vm.reintentar,
    onBack: () {},
  );

  Widget _contenido(EstadisticasViewModel vm, StatsSnapshot? snapshot) {
    if (snapshot == null) {
      return _sinUsos();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.datosAnteriores)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Datos anteriores',
              key: ValueKey<String>('stats-datos-anteriores'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StyleMateColors.oldMoneyText,
              ),
            ),
          ),
        _subTabs(),
        const SizedBox(height: 12),
        if (_segmento == 0) _resumen(vm, snapshot) else _uso(vm, snapshot),
      ],
    );
  }

  Widget _subTabs() => Container(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: StyleMateColors.oldMoneyLine)),
    ),
    child: Row(
      children: [
        Expanded(child: _subTab('Resumen', 0, 'stats-subtab-resumen')),
        Expanded(child: _subTab('Uso', 1, 'stats-subtab-uso')),
      ],
    ),
  );

  Widget _subTab(String etiqueta, int indice, String clave) {
    final activo = _segmento == indice;
    return Semantics(
      button: true,
      selected: activo,
      label: etiqueta,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey<String>(clave),
        onTap: () {
          if (_segmento != indice) {
            setState(() => _segmento = indice);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 46,
              child: Center(
                child: Text(
                  etiqueta,
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                    fontSize: 15,
                    fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                    color: activo
                        ? StyleMateColors.oldMoneyText
                        : StyleMateColors.oldMoneyMuted,
                    height: 1.2,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: StyleMateTheme.motionFast,
              height: 2,
              color: activo
                  ? StyleMateColors.oldMoneyGold
                  : const Color(0x00000000),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resumen(EstadisticasViewModel vm, StatsSnapshot snapshot) {
    final total = snapshot.totales;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StatsEncabezado(titulo: 'Tu armario actual'),
        _filasDeTarjetas(<Widget>[
          _KpiOldMoney(
            key: const ValueKey('stats-prendas-actuales'),
            titulo: 'Prendas actuales',
            valor: '${total.prendasActuales}',
            icono: flutter.Icons.checkroom,
          ),
          _KpiOldMoney(
            key: const ValueKey('stats-outfits-guardados'),
            titulo: 'Outfits guardados',
            valor: '${total.outfitsGuardados}',
            icono: flutter.Icons.bookmark,
          ),
        ]),
        const SizedBox(height: 16),
        _tarjetaOldMoney(
          child: GraficoUsoPeriodo(
            serie: snapshot.serieDiaria,
            detalle: vm.periodoVisible,
          ),
        ),
        // El vacío se conserva también en el resumen: sin usos no se finge
        // actividad y se ofrece el mismo acceso a guardados.
        if (snapshot.sinUsos) ...[const SizedBox(height: 16), _sinUsos()],
      ],
    );
  }

  Widget _uso(EstadisticasViewModel vm, StatsSnapshot snapshot) {
    final total = snapshot.totales;
    // TASK-130: una sola prenda en «Más usada» y hasta tres nunca usadas,
    // rotando la selección cada día civil. TASK-187 solo cambia la
    // presentación: la consulta y estos cálculos son los mismos.
    final masUsada = snapshot.usosPorPrenda.isEmpty
        ? null
        : snapshot.usosPorPrenda.reduce((a, b) => b.usos > a.usos ? b : a);
    final menosUsadas = prendasMenosUsadasDelDia(
      snapshot.menosUsadas,
      dia: FechaCivil.hoy(),
    );
    // TASK-187: no se añade FAB «+». Estadísticas solo consulta agregados y no
    // tiene una acción real de alta; un botón así sería un control muerto.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tarjetaOldMoney(
          child: AnilloRotacion(
            porcentaje: total.rotacionLegible,
            usados: total.outfitsUsadosDistintos,
            guardados:
                total.outfitsGuardadosRelevantes ?? total.outfitsGuardados,
            incoherente: total.rotacionIncoherente,
          ),
        ),
        const SizedBox(height: 16),
        if (snapshot.sinUsos)
          _sinUsos()
        else
          _prendasDestacadas(masUsada: masUsada, menosUsadas: menosUsadas),
        const SizedBox(height: 20),
        StatsEncabezado(titulo: 'En el periodo', detalle: vm.periodoVisible),
        _filasDeTarjetas(<Widget>[
          _KpiOldMoney(
            key: const ValueKey('stats-usados-distintos'),
            titulo: 'Outfits usados (distintos)',
            valor: '${total.outfitsUsadosDistintos}',
            icono: flutter.Icons.check_circle,
          ),
          _KpiOldMoney(
            key: const ValueKey('stats-registros-uso'),
            titulo: 'Registros de uso',
            valor: '${total.eventosUso}',
            icono: flutter.Icons.history,
          ),
        ]),
        if (total.planificados != null ||
            total.outfitsPlanificadosDistintos != null ||
            total.sinUsar != null) ...[
          const SizedBox(height: 8),
          _filasDeTarjetas(<Widget>[
            if (total.planificados != null)
              _KpiOldMoney(
                key: const ValueKey('stats-planificados'),
                titulo: 'Planificados',
                valor: '${total.planificados}',
                icono: flutter.Icons.calendar_month,
              ),
            if (total.outfitsPlanificadosDistintos != null)
              _KpiOldMoney(
                key: const ValueKey('stats-planificados-distintos'),
                titulo: 'Outfits planificados (distintos)',
                valor: '${total.outfitsPlanificadosDistintos}',
                icono: flutter.Icons.event,
              ),
            if (total.sinUsar != null)
              _KpiOldMoney(
                key: const ValueKey('stats-sin-usar'),
                titulo: 'Sin usar',
                valor: '${total.sinUsar}',
                icono: flutter.Icons.remove,
              ),
          ]),
        ],
        const SizedBox(height: 16),
        const StatsGlosario(),
      ],
    );
  }

  Widget _filasDeTarjetas(
    List<Widget> tarjetas, {
    bool igualarAlturas = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final escala = MediaQuery.textScalerOf(context).scale(16) / 16;
        if (constraints.maxWidth < 280 || escala > 1.2) {
          return SizedBox(
            width: constraints.maxWidth.isFinite ? constraints.maxWidth : 320,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tarjeta in tarjetas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: tarjeta,
                  ),
              ],
            ),
          );
        }
        final ancho = (constraints.maxWidth - 8) / 2;
        if (igualarAlturas && tarjetas.length == 2) {
          // Las dos tarjetas destacadas comparten alto para que la pareja se
          // lea como un bloque, sin recortar el contenido más largo.
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: ancho, child: tarjetas[0]),
                const SizedBox(width: 8),
                SizedBox(width: ancho, child: tarjetas[1]),
              ],
            ),
          );
        }
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tarjeta in tarjetas)
              SizedBox(width: ancho, child: tarjeta),
          ],
        );
      },
    );
  }

  /// Dos tarjetas destacadas lado a lado con la prenda más usada y la primera
  /// de la lista real de menos usadas. El resto de esa lista se conserva
  /// accesible justo debajo, sin repetir la que ya está destacada.
  Widget _prendasDestacadas({
    required UsoPrenda? masUsada,
    required List<UsoPrenda> menosUsadas,
  }) {
    final primeraMenos = menosUsadas.isEmpty ? null : menosUsadas.first;
    final resto = menosUsadas.length > 1
        ? menosUsadas.sublist(1)
        : const <UsoPrenda>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filasDeTarjetas(<Widget>[
          StatsPrendaDestacada(
            key: const ValueKey<String>('stats-mas-usada'),
            clave: 'stats-mas-usada',
            titulo: 'Más usada',
            nombre: masUsada == null ? null : _nombreDe(masUsada),
            usos: masUsada?.usos,
            foto: masUsada == null
                ? null
                : widget.fotoDe?.call(masUsada.garmentId),
            vacio: 'Aún no hay prendas usadas en el periodo.',
          ),
          StatsPrendaDestacada(
            key: const ValueKey<String>('stats-menos-usada'),
            clave: 'stats-menos-usada',
            titulo: 'Menos usada',
            nombre: primeraMenos == null ? null : _nombreDe(primeraMenos),
            usos: primeraMenos?.usos,
            foto: primeraMenos == null
                ? null
                : widget.fotoDe?.call(primeraMenos.garmentId),
            vacio: 'No hay prendas sin usar en el periodo.',
          ),
        ], igualarAlturas: true),
        if (resto.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Otras prendas sin usar',
            style: TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: StyleMateColors.oldMoneyText,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          for (final prenda in resto) _filaPrenda(prenda, 'Menos usada'),
        ],
      ],
    );
  }

  String _nombreDe(UsoPrenda prenda) {
    final inventarioEtiqueta = widget.etiquetaDe?.call(prenda.garmentId) ?? '';
    return inventarioEtiqueta.isNotEmpty && inventarioEtiqueta != 'Prenda'
        ? inventarioEtiqueta
        : prenda.nombre;
  }

  Widget _filaPrenda(UsoPrenda prenda, String serie) {
    final nombre = _nombreDe(prenda);
    return Semantics(
      container: true,
      label: '$nombre, ${prenda.usos} usos en el periodo seleccionado',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              HistorialMiniatura(
                foto: widget.fotoDe?.call(prenda.garmentId),
                etiqueta: nombre,
                tamano: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StyleMateColors.oldMoneyText,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${prenda.usos} usos en el periodo · $serie',
                      style: const TextStyle(
                        fontSize: 11,
                        color: StyleMateColors.oldMoneyMuted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sinUsos() => Semantics(
    container: true,
    label:
        'Aún no hay usos en este periodo. Cuando confirmes un outfit como '
        'usado, verás aquí tus cifras.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: StyleMateColors.oldMoneyCream,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                flutter.Icons.insights,
                size: 20,
                color: StyleMateColors.oldMoneyGold,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Aún no hay usos en este periodo. Cuando confirmes un '
                  'outfit como usado, verás aquí tus cifras.',
                  key: ValueKey<String>('stats-vacio-usos'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: StyleMateColors.oldMoneyText,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.onVerGuardados != null) ...[
          const SizedBox(height: 4),
          HistorialFilaBoton(
            etiqueta: 'Ver guardados',
            icono: flutter.Icons.bookmark_border,
            onPressed: widget.onVerGuardados,
            clave: 'stats-ver-guardados',
          ),
        ],
      ],
    ),
  );
}

BoxDecoration _decoracionOldMoney() => BoxDecoration(
  color: StyleMateColors.oldMoneyCream,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(
    color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.55),
  ),
);

Widget _tarjetaOldMoney({required Widget child}) => Container(
  padding: const EdgeInsets.all(14),
  decoration: _decoracionOldMoney(),
  child: child,
);

/// KPI Old Money: crema, borde dorado, texto oscuro y cifra en `fontDisplay`.
class _KpiOldMoney extends StatelessWidget {
  const _KpiOldMoney({
    super.key,
    required this.titulo,
    required this.valor,
    this.icono,
  });

  final String titulo;
  final String valor;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$titulo, $valor',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: _decoracionOldMoney(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontFamily: StyleMateTypography.fontDisplay,
                      fontFamilyFallback:
                          StyleMateTypography.fontFamilyFallback,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: StyleMateColors.oldMoneyText,
                      height: 1.25,
                    ),
                  ),
                ),
                if (icono != null) ...[
                  const SizedBox(width: 6),
                  Icon(icono, size: 16, color: StyleMateColors.oldMoneyGold),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              valor,
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: StyleMateColors.oldMoneyText,
                height: 1.05,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
