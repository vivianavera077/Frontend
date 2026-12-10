// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P21 — Historial de la cuenta autenticada (RF-601/612, CP-37/43).
///
/// TASK-188: tarjetas Old Money con la fecha civil del estado (último uso,
/// plan o guardado), fila de miniaturas reales con scroll y menú de 3 puntos
/// («Ver detalle», «Marcar como usado»). El menú reutiliza el flujo real del
/// detalle ([pedirFechaUso] + [HistorialViewModel.registrarUso]); no cambia
/// consultas, orden de datos ni reglas de uso.
///
/// TASK-205: el título ya informa fecha y estado, así que se retira el chip de
/// estado duplicado. Se conservan el toque de la tarjeta, las miniaturas y el
/// agrupado por mes.
///
/// Sin FAB «+»: esta vista no tiene una acción real de alta; el alta de outfits
/// vive en el módulo de generación y en el estado vacío existente.
class HistoryListScreen extends StatefulWidget {
  const HistoryListScreen({
    super.key,
    required this.viewModel,
    required this.onAbrirDetalle,
    this.selectorFecha,
  });

  final HistorialViewModel viewModel;
  final void Function(ResumenOutfitHistorial outfit) onAbrirDetalle;

  /// En pruebas se inyecta un selector determinista; en producción se usa el
  /// selector nativo en español de [pedirFechaUso]. No altera reglas de uso.
  final FechaPicker? selectorFecha;

  @override
  State<HistoryListScreen> createState() => _HistoryListScreenState();
}

class _HistoryListScreenState extends State<HistoryListScreen> {
  String? _avisoLocal;
  String? _claveAccion;
  String? _outfitAccion;
  String? _fechaAccion;
  String? _solicitudAccion;

  HistorialViewModel get _vm => widget.viewModel;

  String _nuevaSolicitud() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      appBar: null,
      backgroundColor: StyleMateColors.oldMoneyBackground,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (_vm.estado) {
            EstadoCargaHistorial.cargando => StyleMateLoading(
              message: 'Estamos cargando tu historial…',
            ),
            EstadoCargaHistorial.vacio => _vacio(context),
            EstadoCargaHistorial.error => StyleMateErrorState(
              message: _vm.mensajeError ?? 'No pudimos cargar tu historial.',
              onRetry: _vm.cargar,
            ),
            EstadoCargaHistorial.listo => _lista(),
          },
        ],
      ),
    );
  }

  /// Estado vacío Old Money: mismos textos, icono, acción y ruta que antes
  /// (TASK-149), sin editar el widget compartido de otras pantallas.
  Widget _vacio(BuildContext context) {
    return Container(
      key: const ValueKey<String>('historial-vacio'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: StyleMateColors.oldMoneyCream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StyleMateColors.oldMoneyLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            flutter.Icons.history,
            size: 32,
            color: StyleMateColors.oldMoneyGold,
          ),
          const SizedBox(height: 10),
          const Text(
            'Todavía no tienes outfits en tu historial.',
            style: TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: StyleMateColors.oldMoneyText,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Guarda una propuesta para verla aquí con sus fotos y '
            'su estado.',
            style: TextStyle(
              fontSize: 13,
              color: StyleMateColors.oldMoneyMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const ValueKey<String>('historial-vacio-generar'),
            onPressed: () =>
                Navigator.of(context).pushNamed(WardrobeRoutes.register),
            style: FilledButton.styleFrom(
              backgroundColor: StyleMateColors.oldMoneyText,
              foregroundColor: StyleMateColors.oldMoneyCream,
            ),
            icon: const Icon(flutter.Icons.add),
            label: const Text('Generar outfit'),
          ),
        ],
      ),
    );
  }

  Widget _lista() {
    final grupos = _gruposPorMes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Guardar conserva el outfit. Planificar y confirmar su uso son '
          'acciones distintas.',
          style: TextStyle(
            fontSize: 12,
            color: StyleMateColors.oldMoneyMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        _avisos(),
        for (final grupo in grupos) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              grupo.etiqueta,
              key: ValueKey<String>('mes-${grupo.etiqueta}'),
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1.3,
              ),
            ),
          ),
          for (final outfit in grupo.outfits) ...[
            _tarjeta(outfit),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  /// Avisos reales: validación local de fecha, mensaje del ViewModel y error de
  /// la acción con reintento idempotente. Nunca se anuncia un éxito falso.
  Widget _avisos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_avisoLocal != null)
          HistorialFranja(texto: _avisoLocal!, icono: flutter.Icons.event_busy),
        if (_vm.aviso != null)
          HistorialFranja(
            texto: _vm.aviso!,
            icono: flutter.Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: _vm.descartarAviso,
          ),
        if (_vm.claveConError == _claveAccion && _vm.mensajeErrorAccion != null)
          HistorialFranja(
            texto: _vm.mensajeErrorAccion!,
            icono: flutter.Icons.error_outline,
            etiquetaAccion: 'Reintentar',
            onAccion: _reintentar,
          ),
      ],
    );
  }

  /// Fecha real de la tarjeta según el estado literal del contrato: último
  /// uso, plan o guardado. `null` si no hay ninguna fecha real que mostrar.
  static DateTime? _fechaPrincipal(ResumenOutfitHistorial outfit) =>
      switch (outfit.estado) {
        EstadoHistorial.usado =>
          _fechaDe(outfit.ultimoUso) ??
              (outfit.eventos.isEmpty
                  ? null
                  : _fechaDe(outfit.eventos.first.fechaUso)),
        EstadoHistorial.planificado =>
          outfit.planes.isNotEmpty
              ? _fechaDe(outfit.planes.first)
              : (outfit.planesDetalle.isNotEmpty
                    ? _fechaDe(outfit.planesDetalle.first.fecha)
                    : null),
        EstadoHistorial.guardado => _fechaDe(outfit.fechaCreacion),
      };

  /// Acepta fechas civiles (`YYYY-MM-DD`) o timestamps del contrato, igual que
  /// los modelos; solo usa componentes locales y nunca inventa una fecha.
  static DateTime? _fechaDe(Object? valor) {
    final civil = FechaCivil.desdeTexto(valor);
    if (civil != null) {
      return civil;
    }
    if (valor is String) {
      final fecha = DateTime.tryParse(valor.trim());
      if (fecha != null) {
        return DateTime(fecha.year, fecha.month, fecha.day);
      }
    }
    return null;
  }

  /// «Diciembre 6, 2026»: fecha civil en español de la referencia Old Money.
  static String _formatoFecha(DateTime fecha) {
    final nombre = FechaCivil.meses[fecha.month - 1];
    return '${nombre[0].toUpperCase()}${nombre.substring(1)} ${fecha.day}, '
        '${fecha.year}';
  }

  static String tituloTexto(ResumenOutfitHistorial outfit) {
    final fecha = _fechaPrincipal(outfit);
    if (fecha == null) {
      return outfit.estado == EstadoHistorial.guardado
          ? 'Outfit guardado'
          : 'Sin fecha · ${outfit.estado.etiqueta}';
    }
    return '${_formatoFecha(fecha)} · ${outfit.estado.etiqueta}';
  }

  /// Mes de la instantánea, solo para agrupar: nunca se muestra una fecha
  /// inventada ni se altera la fecha original de la tarjeta.
  static DateTime? _mesDe(ResumenOutfitHistorial outfit) {
    final civil = FechaCivil.desdeTexto(outfit.fechaCreacion);
    if (civil != null) {
      return DateTime(civil.year, civil.month);
    }
    final texto = outfit.fechaCreacion;
    if (texto == null) {
      return null;
    }
    final fecha = DateTime.tryParse(texto.trim());
    return fecha == null ? null : DateTime(fecha.year, fecha.month);
  }

  List<_GrupoMes> _gruposPorMes() {
    final porMes = <String, List<ResumenOutfitHistorial>>{};
    final etiquetas = <String, String>{};
    final sinFecha = <ResumenOutfitHistorial>[];
    for (final outfit in _vm.outfits) {
      final mes = _mesDe(outfit);
      if (mes == null) {
        sinFecha.add(outfit);
        continue;
      }
      final clave = '${mes.year}-${mes.month.toString().padLeft(2, '0')}';
      (porMes[clave] ??= <ResumenOutfitHistorial>[]).add(outfit);
      final nombre = FechaCivil.meses[mes.month - 1];
      etiquetas[clave] =
          '${nombre[0].toUpperCase()}${nombre.substring(1)} de ${mes.year}';
    }
    final hoy = FechaCivil.hoy();
    final mesActual = '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}';
    final claves = porMes.keys.toList()
      ..sort((a, b) {
        if (a == mesActual) {
          return -1;
        }
        if (b == mesActual) {
          return 1;
        }
        return b.compareTo(a);
      });
    return <_GrupoMes>[
      for (final clave in claves) _GrupoMes(etiquetas[clave]!, porMes[clave]!),
      if (sinFecha.isNotEmpty) _GrupoMes('Sin fecha', sinFecha),
    ];
  }

  Widget _tarjeta(ResumenOutfitHistorial outfit) {
    final miniaturas = _vm.miniaturasDe(outfit);
    return StyleMateCard(
      key: ValueKey<String>('tarjeta-historial-${outfit.id}'),
      onTap: () => widget.onAbrirDetalle(outfit),
      semanticLabel: '${tituloTexto(outfit)}. Abrir detalle.',
      color: StyleMateColors.oldMoneyCream,
      borderColor: StyleMateColors.oldMoneyGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tituloTexto(outfit),
                      style: const TextStyle(
                        fontFamily: StyleMateTypography.fontDisplay,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: StyleMateColors.oldMoneyText,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              _menu(outfit),
            ],
          ),
          if (miniaturas.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 64,
              child: SingleChildScrollView(
                key: ValueKey<String>('miniaturas-historial-${outfit.id}'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < miniaturas.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      HistorialMiniatura(
                        foto: _vm.fotoDe(miniaturas[i]),
                        etiqueta: 'Foto de ${_vm.etiquetaDe(miniaturas[i])}',
                        disponible: _vm.sigueDisponible(miniaturas[i]),
                        tamano: 64,
                        ajuste: BoxFit.contain,
                        colorFondo: StyleMateColors.oldMoneyCream,
                        colorBorde: StyleMateColors.oldMoneyGold,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Menú de 3 puntos por tarjeta. Solo expone acciones reales ya existentes:
  /// abrir el detalle y registrar un uso con el mismo flujo del detalle.
  Widget _menu(ResumenOutfitHistorial outfit) {
    return SizedBox(
      width: 48,
      height: 48,
      child: PopupMenuButton<String>(
        key: ValueKey<String>('menu-historial-${outfit.id}'),
        tooltip: 'Acciones del outfit',
        color: StyleMateColors.oldMoneyCream,
        icon: const Icon(
          flutter.Icons.more_vert,
          color: StyleMateColors.oldMoneyText,
        ),
        onSelected: (accion) {
          if (accion == 'detalle') {
            widget.onAbrirDetalle(outfit);
          } else if (accion == 'usado') {
            _marcarComoUsado(outfit);
          }
        },
        itemBuilder: (_) => <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            value: 'detalle',
            key: ValueKey<String>('menu-ver-detalle-${outfit.id}'),
            child: const Text('Ver detalle'),
          ),
          PopupMenuItem<String>(
            value: 'usado',
            key: ValueKey<String>('menu-marcar-usado-${outfit.id}'),
            child: const Text('Marcar como usado'),
          ),
        ],
      ),
    );
  }

  /// Mismo flujo real que `HistoryDetailScreen._marcarComoUsado`: selector de
  /// fecha, validación de fecha no futura, `solicitudId` generado una vez y
  /// `registrarUso` del ViewModel (idempotente). El resultado y los errores se
  /// leen del ViewModel; la lista nunca fabrica un éxito.
  Future<void> _marcarComoUsado(
    ResumenOutfitHistorial outfit, {
    DateTime? fechaReintento,
  }) async {
    final hoy = FechaCivil.hoy();
    final fecha =
        fechaReintento ??
        await pedirFechaUso(
          context: context,
          hoy: hoy,
          picker: widget.selectorFecha,
        );
    if (fecha == null || !mounted) {
      return;
    }
    final civil = FechaCivil.aTexto(fecha);
    if (FechaCivil.esFutura(civil, hoy: hoy)) {
      setState(() => _avisoLocal = HistoryMessages.fechaFutura);
      return;
    }
    final solicitud = fechaReintento == null
        ? _nuevaSolicitud()
        : (_solicitudAccion ?? _nuevaSolicitud());
    setState(() {
      _avisoLocal = null;
      _claveAccion = 'uso:$solicitud';
      _outfitAccion = outfit.id;
      _fechaAccion = civil;
      _solicitudAccion = solicitud;
    });
    await _vm.registrarUso(
      outfitId: outfit.id,
      fechaUso: civil,
      solicitudId: solicitud,
      hoy: FechaCivil.aTexto(hoy),
    );
  }

  Future<void> _reintentar() async {
    final outfitId = _outfitAccion;
    final fecha = _fechaAccion;
    final solicitud = _solicitudAccion;
    if (outfitId == null || fecha == null || solicitud == null) {
      return;
    }
    ResumenOutfitHistorial? outfit;
    for (final candidato in _vm.outfits) {
      if (candidato.id == outfitId) {
        outfit = candidato;
        break;
      }
    }
    final civil = FechaCivil.desdeTexto(fecha);
    if (outfit == null || civil == null) {
      return;
    }
    await _marcarComoUsado(outfit, fechaReintento: civil);
  }
}

/// Grupo visual del listado: un mes con su rótulo y sus outfits.
class _GrupoMes {
  const _GrupoMes(this.etiqueta, this.outfits);

  final String etiqueta;
  final List<ResumenOutfitHistorial> outfits;
}
