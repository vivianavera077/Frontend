// P23 — Estadísticas. TERCERA sección de la pestaña «Historial» existente:
// sin ruta nueva, sin cuarto destino en la NavigationBar y sin logotipo extra.
// Todas las cifras proceden de GET /api/v1/stats con el JWT de la sesión.
// TASK-009: `flutter.Icons` evita el glifo incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/widgets/stats_charts.dart';
import 'package:stylemate/features/stats/widgets/stats_widgets.dart';
import 'package:stylemate/features/stats/widgets/stylemate_dashboard.dart';

class EstadisticasTab extends StatefulWidget {
  const EstadisticasTab({
    super.key,
    required this.viewModel,
    this.fotoDe,
    this.etiquetaDe,
    this.onVerGuardados,
  });

  final EstadisticasViewModel viewModel;

  /// Miniaturas y nombres reales del inventario propio de la sesión (M6/P20).
  /// Nunca se consulta una foto externa ni de otra cuenta.
  final String? Function(String garmentId)? fotoDe;
  final String Function(String garmentId)? etiquetaDe;

  /// Conmuta a la sección Guardados de Historial, sin rutas nuevas.
  final VoidCallback? onVerGuardados;

  @override
  State<EstadisticasTab> createState() => _EstadisticasTabState();
}

class _EstadisticasTabState extends State<EstadisticasTab> {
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
    return SingleChildScrollView(
      key: const ValueKey<String>('p23-scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cabecera(vm),
          const SizedBox(height: 12),
          _filtros(vm),
          const SizedBox(height: 8),
          Text(
            vm.periodoVisible,
            key: const ValueKey<String>('stats-periodo'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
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
          const SizedBox(height: 12),
          switch (vm.estado) {
            EstadoCargaEstadisticas.cargando => _cargando(),
            EstadoCargaEstadisticas.error => _error(vm),
            EstadoCargaEstadisticas.listo ||
            EstadoCargaEstadisticas.vacio => _contenido(vm, vm.snapshot),
          },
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
              style: Theme.of(context).textTheme.titleLarge,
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
          color: StyleMateTheme.muted,
          height: 1.3,
        ),
      ),
    ],
  );

  Widget _filtros(EstadisticasViewModel vm) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StyleMateCatalogChip(
            value: 'stats-7',
            label: '7 días',
            selected: vm.tipo == TipoPeriodoStats.siete,
            onSelected: (_) => vm.seleccionarPreset(TipoPeriodoStats.siete),
          ),
          StyleMateCatalogChip(
            value: 'stats-30',
            label: '30 días',
            selected: vm.tipo == TipoPeriodoStats.treinta,
            onSelected: (_) => vm.seleccionarPreset(TipoPeriodoStats.treinta),
          ),
          StyleMateCatalogChip(
            value: 'stats-90',
            label: '90 días',
            selected: vm.tipo == TipoPeriodoStats.noventa,
            onSelected: (_) => vm.seleccionarPreset(TipoPeriodoStats.noventa),
          ),
          StyleMateCatalogChip(
            value: 'stats-personalizado',
            label: 'Personalizado',
            selected: vm.esPersonalizado,
            onSelected: (_) => vm.seleccionarPersonalizado(),
          ),
        ],
      ),
      if (vm.esPersonalizado) ...[
        const SizedBox(height: 8),
        _rangoPersonalizado(vm),
      ],
    ],
  );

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
        HistorialFilaBoton(
          etiqueta: 'Aplicar',
          icono: flutter.Icons.check,
          onPressed: vm.puedeAplicar ? vm.aplicarPersonalizado : null,
          habilitado: vm.puedeAplicar,
          clave: 'stats-aplicar',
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
              color: StyleMateTheme.complementary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StyleMateTheme.primary),
            ),
            child: Text(
              '$etiqueta: $visible',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
                height: 1.3,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cargando() => KeyedSubtree(
    key: const ValueKey<String>('stats-cargando'),
    child: HistorialFranja(
      texto: 'Preparando tus estadísticas…',
      icono: flutter.Icons.hourglass_empty,
    ),
  );

  Widget _error(EstadisticasViewModel vm) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KeyedSubtree(
        key: const ValueKey<String>('stats-error'),
        child: HistorialFranja(
          texto: vm.mensajeError ?? StatsMessages.generic,
          icono: flutter.Icons.info_outline,
          etiquetaAccion: 'Reintentar',
          onAccion: vm.reintentar,
        ),
      ),
      if (vm.snapshot != null) _contenido(vm, vm.snapshot),
    ],
  );

  Widget _contenido(EstadisticasViewModel vm, StatsSnapshot? snapshot) {
    if (snapshot == null) {
      return _sinUsos();
    }
    final total = snapshot.totales;
    final extras = snapshot is StyleMateStatsSnapshot ? snapshot : null;
    return StyleMateDashboard(
      title: 'Datos de uso real',
      subtitle: 'Solo usos confirmados; planificaciones no cuentan.',
      children: [
        Column(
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
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
            const StatsEncabezado(
              titulo: 'Tu armario hoy',
              detalle: 'Total actual · no cambia con el filtro',
            ),
            _filasDeTarjetas(<Widget>[
              StatsTarjeta(
                clave: 'stats-prendas-actuales',
                titulo: 'Prendas actuales',
                valor: '${total.prendasActuales}',
                contexto:
                    'Prendas registradas en tu armario a hoy. '
                    'No cambia con el filtro.',
                etiquetaTotal: 'Total actual · no cambia con el filtro',
              ),
              StatsTarjeta(
                clave: 'stats-outfits-guardados',
                titulo: 'Outfits guardados',
                valor: '${total.outfitsGuardados}',
                contexto:
                    'Combinaciones que guardaste. Guardar no significa usar.',
                etiquetaTotal: 'Total actual · no cambia con el filtro',
              ),
            ]),
            StatsEncabezado(
              titulo: 'En el periodo',
              detalle: vm.periodoVisible,
            ),
            _filasDeTarjetas(<Widget>[
              StatsTarjeta(
                clave: 'stats-usados-distintos',
                titulo: 'Outfits usados (distintos)',
                valor: '${total.outfitsUsadosDistintos}',
                contexto:
                    'Outfits diferentes con al menos un uso confirmado '
                    'en el periodo.',
              ),
              StatsTarjeta(
                clave: 'stats-registros-uso',
                titulo: 'Registros de uso',
                valor: '${total.eventosUso}',
                contexto:
                    'Veces que confirmaste un uso. Un mismo outfit puede '
                    'aparecer en varios días.',
              ),
            ]),
            if (extras?.planificados != null ||
                extras?.outfitsPlanificadosDistintos != null ||
                extras?.sinUsar != null)
              _filasDeTarjetas(<Widget>[
                if (extras?.planificados != null)
                  StatsTarjeta(
                    clave: 'stats-planificados',
                    titulo: 'Planificados',
                    valor: '${extras!.planificados}',
                    contexto: 'Planes reales, separados de usos. No suman uso ni rotación.',
                  ),
                if (extras?.outfitsPlanificadosDistintos != null)
                  StatsTarjeta(
                    clave: 'stats-planificados-distintos',
                    titulo: 'Outfits planificados (distintos)',
                    valor: '${extras!.outfitsPlanificadosDistintos}',
                    contexto:
                        'Outfits distintos con plan; no cuentan como usados.',
                  ),
                if (extras?.sinUsar != null)
                  StatsTarjeta(
                    clave: 'stats-sin-usar',
                    titulo: 'Sin usar',
                    valor: '${extras!.sinUsar}',
                    contexto: 'Guardados relevantes sin uso confirmado en el periodo.',
                  ),
              ]),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StyleMateTheme.complementary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: StyleMateTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Rotación',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AnilloRotacion(
                    porcentaje: total.rotacionLegible,
                    usados: total.outfitsUsadosDistintos,
                    guardados:
                        extras?.outfitsGuardadosRelevantes ??
                        total.outfitsGuardados,
                    incoherente: total.rotacionIncoherente,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (snapshot.sinUsos) _sinUsos() else _detalle(snapshot),
            // Definiciones contextuales permanecen visibles; no se añade glosario.
            const SizedBox(height: 16),
          ],
        ),
        const StatsGlosario(),
      ],
    );
  }

  /// A 320 dp, máximo dos tarjetas por fila; con fuente ampliada pasan a una.
  /// Los valores ya son los reales del backend: no se pintan números de ejemplo.
  Widget _filasDeTarjetas(List<Widget> tarjetas) {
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

  Widget _detalle(StatsSnapshot snapshot) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GraficoBarras(
        titulo: 'Categorías frecuentes',
        barras: ResumenBarras.deConteos(snapshot.categorias),
      ),
      const SizedBox(height: 16),
      const Text(
        'Más usadas',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: StyleMateTheme.contrast,
          height: 1.3,
        ),
      ),
      const SizedBox(height: 8),
      for (final prenda in snapshot.usosPorPrenda)
        _filaPrenda(prenda, 'Más usadas'),
      const SizedBox(height: 16),
      const Text(
        'Menos usadas',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: StyleMateTheme.contrast,
          height: 1.3,
        ),
      ),
      const SizedBox(height: 8),
      // Incluye siempre las prendas activas con cero usos (RF-703/CP-45).
      for (final prenda in snapshot.menosUsadas)
        _filaPrenda(prenda, 'Menos usadas'),
      const SizedBox(height: 16),
      GraficoBarras(
        titulo: 'Colores registrados',
        barras: ResumenBarras.deColores(snapshot.coloresRegistrados),
        sufijo: 'prendas',
        mostrarColores: true,
        leyenda:
            'Colores registrados: '
            '${snapshot.coloresRegistrados.fold<int>(0, (suma, color) => suma + color.prendas)} prendas',
        nota: snapshot.coloresSinUsos.isEmpty
            ? null
            : 'Sin usos en el periodo: ${snapshot.coloresSinUsos.join(', ')}.',
      ),
      const SizedBox(height: 16),
      GraficoBarras(
        titulo: 'Colores usados',
        barras: ResumenBarras.deColores(snapshot.coloresUsados),
        sufijo: 'prendas',
        mostrarColores: true,
        leyenda:
            'Colores usados: '
            '${snapshot.coloresUsados.fold<int>(0, (suma, color) => suma + color.prendas)} prendas',
      ),
      const SizedBox(height: 16),
      GraficoBarras(
        titulo: 'Estilos de outfits usados',
        barras: ResumenBarras.deConteos(snapshot.estilos),
        nota:
            'Solo usos confirmados. Un outfit con varios estilos aporta '
            'una unidad a cada estilo; las planificaciones no cuentan.',
      ),
      const SizedBox(height: 16),
      GraficoBarras(
        titulo: 'Ocasiones de outfits usados',
        barras: ResumenBarras.deConteos(snapshot.ocasiones),
        nota: 'Solo usos confirmados; las ocasiones planificadas no cuentan.',
      ),
    ],
  );

  Widget _filaPrenda(UsoPrenda prenda, String serie) {
    final inventarioEtiqueta = widget.etiquetaDe?.call(prenda.garmentId) ?? '';
    final nombre =
        inventarioEtiqueta.isNotEmpty && inventarioEtiqueta != 'Prenda'
        ? inventarioEtiqueta
        : prenda.nombre;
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
                        color: StyleMateTheme.contrast,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${prenda.usos} usos en el periodo · $serie',
                      style: const TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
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
        // TASK-070 §1.2: vacío ≠ error. Sin borde izquierdo grueso, con icono
        // informativo y una sola acción; el error conserva la franja violeta.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: StyleMateTheme.secondary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                flutter.Icons.insights,
                size: 20,
                color: StyleMateTheme.primary,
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
                    color: StyleMateTheme.contrast,
                    height: 1.3,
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
