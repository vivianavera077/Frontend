import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/assistant/widgets/assistant_flat_lay.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/home/view_models/home_view_model.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

/// Paleta Old Money de Inicio: crema, dorado y café sobre marfil.
abstract final class HomePalette {
  static const Color fondo = StyleMateColors.oldMoneyBackground;
  static const Color crema = StyleMateColors.oldMoneyCream;
  static const Color dorado = StyleMateColors.oldMoneyGold;
  static const Color doradoSuave = StyleMateColors.oldMoneyGoldSoft;
  static const Color texto = StyleMateColors.oldMoneyText;
  static const Color tenue = StyleMateColors.oldMoneyMuted;
  static const Color linea = StyleMateColors.oldMoneyLine;
  static const Color foto = StyleMateColors.oldMoneyPhotoBackground;
  static const Color error = StyleMateColors.destructiveSurface;
  static const Color onError = StyleMateColors.destructive;

  /// Serif de la app con reserva segura si la fuente empaquetada no cargó.
  static const TextStyle serif = TextStyle(
    fontFamily: 'PlayfairDisplay',
    fontFamilyFallback: <String>['serif', 'Roboto'],
  );
}

const List<String> _mesesCortos = <String>[
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

String _fechaCorta(DateTime fecha) =>
    '${fecha.day} ${_mesesCortos[fecha.month - 1]}';

String _etiquetaPrenda(Garment prenda) {
  final nombre = prenda.nombreEtiqueta?.trim() ?? '';
  return nombre.isNotEmpty
      ? nombre
      : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
}

/// Encabezado: logo oficial, saludo por hora con el nombre real y píldora del
/// asistente existente. A 320 dp o con fuente ampliada se apila sin desbordar.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.saludo, this.onAbrirEstilista});

  final String saludo;
  final VoidCallback? onAbrirEstilista;

  /// TASK-200: ancho común del logo oficial en Inicio, Armario y Perfil.
  static const double logoWidth = 84;

  /// El mismo asset oficial que el resto de la app, sin recorte ni sustituto.
  Widget _logo() => const StyleMateLogo(width: logoWidth);

  Widget? _pildora() {
    final accion = onAbrirEstilista;
    if (accion == null) {
      return null;
    }
    return Semantics(
      button: true,
      label: 'Abrir Estilista IA',
      child: Material(
        color: HomePalette.doradoSuave,
        shape: StadiumBorder(
          side: BorderSide(color: HomePalette.dorado.withValues(alpha: 0.7)),
        ),
        child: InkWell(
          key: const ValueKey<String>('home-estilista-pill'),
          customBorder: const StadiumBorder(),
          onTap: accion,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: HomePalette.texto,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Estilista IA',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: HomePalette.texto,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _saludo() => Text(
    saludo,
    key: const ValueKey<String>('home-saludo'),
    style: HomePalette.serif.copyWith(
      fontSize: 22,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: HomePalette.texto,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context).scale(1);
    final pildora = _pildora();
    return LayoutBuilder(
      builder: (context, constraints) {
        final compacto = constraints.maxWidth < 360 || escala > 1.25;
        if (compacto) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _logo(),
                  const Spacer(),
                  if (pildora != null) Flexible(child: pildora),
                ],
              ),
              const SizedBox(height: 10),
              _saludo(),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            _logo(),
            const SizedBox(width: 12),
            Expanded(child: _saludo()),
            if (pildora != null) ...<Widget>[const SizedBox(width: 8), pildora],
          ],
        );
      },
    );
  }
}

/// Tarjeta «Tu look de hoy»: flat-lay de prendas reales, razón del estilista,
/// chips honestos y acciones de agendar/regenerar.
class HomeLookCard extends StatelessWidget {
  const HomeLookCard({
    super.key,
    required this.cargando,
    required this.look,
    required this.mensaje,
    required this.regenerando,
    required this.planificando,
    this.onReintentar,
    this.onOtroLook,
    this.onAgendar,
  });

  final bool cargando;
  final HomeLook? look;
  final String? mensaje;
  final bool regenerando;
  final bool planificando;
  final VoidCallback? onReintentar;
  final VoidCallback? onOtroLook;
  final VoidCallback? onAgendar;

  Widget _marco({required Widget child}) => Container(
    key: const ValueKey<String>('home-look-card'),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: HomePalette.crema,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: HomePalette.linea),
    ),
    child: child,
  );

  Widget _titulo() => Row(
    children: <Widget>[
      Expanded(
        child: Text(
          'Tu look de hoy',
          style: HomePalette.serif.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: HomePalette.texto,
          ),
        ),
      ),
      const Icon(Icons.auto_awesome, size: 18, color: HomePalette.dorado),
    ],
  );

  Widget _flatLay(HomeLook actual) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Container(
      key: ValueKey<String>('home-look-flatlay-${actual.firma}'),
      color: HomePalette.foto,
      child: AssistantFlatLay(
        piezas: <AssistantFlatLayPieza>[
          for (final pieza in actual.piezas)
            AssistantFlatLayPieza(
              rol: pieza.rol,
              etiqueta: _etiquetaPrenda(pieza.garment),
              fotoUrl: pieza.garment.photoUrl,
              posicion: pieza.posicion,
            ),
        ],
      ),
    ),
  );

  Widget _chip(String texto, {IconData? icono}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: HomePalette.doradoSuave,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icono != null) ...<Widget>[
          Icon(icono, size: 13, color: HomePalette.texto),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            texto,
            softWrap: true,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: HomePalette.texto,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _contenido() {
    if (cargando) {
      // Estado estático y accesible: un indicador animado dejaría la interfaz
      // sin poder estabilizarse mientras se espera al armario o al estilista.
      return Semantics(
        container: true,
        liveRegion: true,
        label: 'Preparando tu look',
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HomePalette.doradoSuave,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Preparando tu look con prendas reales de tu armario…',
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: HomePalette.texto,
            ),
          ),
        ),
      );
    }
    final actual = look;
    if (actual == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            mensaje ?? 'Todavía no hay un look para hoy.',
            key: const ValueKey<String>('home-look-mensaje'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: HomePalette.tenue,
            ),
          ),
          if (onReintentar != null) ...<Widget>[
            const SizedBox(height: 12),
            StyleMateButton(
              key: const ValueKey<String>('home-look-reintentar'),
              label: 'Reintentar',
              variant: StyleMateButtonType.secondary,
              onPressed: onReintentar,
            ),
          ],
        ],
      );
    }
    final temperatura = actual.temperatura;
    final clima = actual.clima;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _flatLay(actual),
        if (actual.explicacion.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            actual.explicacion,
            key: const ValueKey<String>('home-look-explicacion'),
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: HomePalette.tenue,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            // Solo lectura real: sin consulta no hay grados que mostrar.
            if (temperatura != null)
              _chip(
                '${temperatura.round()} °C',
                icono: Icons.thermostat_outlined,
              ),
            if (clima != null && clima.trim().isNotEmpty)
              _chip(
                GenerationOptions.etiquetaClima(clima),
                icono: Icons.wb_cloudy_outlined,
              ),
            if (actual.todoDisponible)
              _chip('Todo disponible', icono: Icons.check_circle_outline),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            StyleMateButton(
              key: const ValueKey<String>('home-look-agendar'),
              label: 'Agendar',
              icon: Icons.event_available_outlined,
              isLoading: planificando,
              enabled: !planificando && !regenerando,
              onPressed: onAgendar,
            ),
            StyleMateButton(
              key: const ValueKey<String>('home-look-otro'),
              label: 'Otro look',
              variant: StyleMateButtonType.secondary,
              icon: Icons.refresh,
              isLoading: regenerando,
              enabled: !planificando && !regenerando,
              onPressed: onOtroLook,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _marco(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[_titulo(), const SizedBox(height: 12), _contenido()],
    ),
  );
}

/// Agenda de hoy + 3 días con planes reales; si no hay planes, solo hoy y la
/// acción de planificar.
class HomeAgendaSection extends StatelessWidget {
  const HomeAgendaSection({
    super.key,
    required this.hoy,
    required this.dias,
    required this.cargando,
    required this.mensaje,
    required this.puedePlanificar,
    required this.planificando,
    this.onPlanificar,
  });

  final DateTime hoy;
  final List<HomeDiaAgenda> dias;
  final bool cargando;
  final String? mensaje;
  final bool puedePlanificar;
  final bool planificando;
  final VoidCallback? onPlanificar;

  Widget _dia(HomeDiaAgenda dia) => Container(
    key: ValueKey<String>('home-agenda-dia-${dia.fecha.toIso8601String()}'),
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: HomePalette.crema,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: HomePalette.linea),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                etiquetaDiaAgenda(dia.fecha, hoy),
                style: HomePalette.serif.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: HomePalette.texto,
                ),
              ),
            ),
            Text(
              _fechaCorta(dia.fecha),
              style: const TextStyle(fontSize: 12, color: HomePalette.tenue),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (dia.planes.isEmpty)
          const Text(
            'Sin planes',
            style: TextStyle(fontSize: 12.5, color: HomePalette.tenue),
          )
        else
          for (final plan in dia.planes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  if (plan.miniaturaUrls.isNotEmpty) ...<Widget>[
                    Wrap(
                      spacing: 4,
                      children: <Widget>[
                        for (final url in plan.miniaturaUrls)
                          SizedBox(
                            width: 30,
                            height: 30,
                            child: StyleMatePhoto(
                              key: ValueKey<String>(
                                'home-agenda-mini-${dia.fecha.toIso8601String()}-'
                                '${plan.outfitId}-$url',
                              ),
                              imageUrl: url,
                              semanticLabel: 'Miniatura de prenda planificada',
                              cacheWidth: 60,
                              borderRadius: 6,
                              backgroundColor: HomePalette.foto,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      plan.resumen.trim().isEmpty
                          ? 'Outfit planificado'
                          : plan.resumen,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: HomePalette.texto,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey<String>('home-agenda'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Agenda de la semana',
          style: HomePalette.serif.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: HomePalette.texto,
          ),
        ),
        const SizedBox(height: 10),
        if (mensaje != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: <Widget>[
                if (cargando) ...<Widget>[
                  const Icon(
                    Icons.hourglass_top,
                    size: 14,
                    color: HomePalette.tenue,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    mensaje!,
                    key: const ValueKey<String>('home-agenda-mensaje'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: HomePalette.tenue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final dia in dias) _dia(dia),
        if (onPlanificar != null)
          StyleMateButton(
            key: const ValueKey<String>('home-planificar'),
            label: 'Planificar',
            icon: Icons.edit_calendar_outlined,
            variant: StyleMateButtonType.secondary,
            isLoading: planificando,
            enabled: puedePlanificar && !planificando,
            disabledReason: puedePlanificar
                ? null
                : 'Necesitas un look y la planificación del historial.',
            onPressed: puedePlanificar && !planificando ? onPlanificar : null,
          ),
      ],
    );
  }
}

/// Anillo de disponibles/totales reales y tarjeta para añadir prenda por la
/// misma ruta del «+» del armario.
class HomeWardrobeSummary extends StatelessWidget {
  const HomeWardrobeSummary({
    super.key,
    required this.disponibles,
    required this.totales,
    this.mostrarAnillo = true,
    this.onAnadir,
  });

  final int disponibles;
  final int totales;

  /// Sin armario de la sesión no se dibuja un anillo 0/0 que parezca real.
  final bool mostrarAnillo;
  final VoidCallback? onAnadir;

  Widget _anillo() {
    final proporcion = totales == 0 ? 0.0 : disponibles / totales;
    return Semantics(
      container: true,
      label: '$disponibles de $totales prendas disponibles para armar outfits',
      child: Container(
        key: const ValueKey<String>('home-anillo'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HomePalette.crema,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomePalette.linea),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 58,
              height: 58,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: <Widget>[
                  CircularProgressIndicator(
                    value: proporcion.clamp(0.0, 1.0),
                    strokeWidth: 5,
                    color: HomePalette.dorado,
                    backgroundColor: HomePalette.doradoSuave,
                  ),
                  Center(
                    child: Text(
                      '$disponibles / $totales',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: HomePalette.texto,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Prendas disponibles',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: HomePalette.texto,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Listas para combinar hoy',
                    style: TextStyle(fontSize: 11.5, color: HomePalette.tenue),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _anadir() => Semantics(
    button: true,
    label: 'Añadir prenda',
    child: Material(
      color: HomePalette.doradoSuave,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const ValueKey<String>('home-add-garment'),
        borderRadius: BorderRadius.circular(16),
        onTap: onAnadir,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: HomePalette.crema,
                  shape: BoxShape.circle,
                  border: Border.all(color: HomePalette.dorado),
                ),
                child: const Icon(
                  Icons.add_a_photo_outlined,
                  color: HomePalette.texto,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '+ Añadir prenda',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: HomePalette.texto,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Fotografía una prenda nueva',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: HomePalette.tenue,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360 || escala > 1.25) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (mostrarAnillo) ...<Widget>[
                _anillo(),
                const SizedBox(height: 10),
              ],
              _anadir(),
            ],
          );
        }
        if (!mostrarAnillo) {
          return _anadir();
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(flex: 3, child: _anillo()),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: _anadir()),
            ],
          ),
        );
      },
    );
  }
}

/// Franja en línea con el resultado real de guardar o planificar.
class HomeAviso extends StatelessWidget {
  const HomeAviso({
    super.key,
    required this.mensaje,
    required this.esError,
    this.onCerrar,
  });

  final String mensaje;
  final bool esError;
  final VoidCallback? onCerrar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: const ValueKey<String>('home-aviso'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: esError ? HomePalette.error : HomePalette.doradoSuave,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: esError
                ? HomePalette.onError
                : HomePalette.dorado.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              esError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: esError ? HomePalette.onError : HomePalette.texto,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mensaje,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: esError ? HomePalette.onError : HomePalette.texto,
                ),
              ),
            ),
            if (onCerrar != null)
              IconButton(
                tooltip: 'Cerrar aviso',
                onPressed: onCerrar,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                color: esError ? HomePalette.onError : HomePalette.texto,
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ),
    );
  }
}
