// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_normalizer.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart'
    show MetadataMatcher;
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

/// «Perchero del día» (TASK-203): tres prendas REALES de Mi armario.
///
/// Recibe solo prendas de la sesión (la pantalla entrega las activas y
/// disponibles) y nunca inventa prendas ni clima. Si puede leer el clima con el
/// permiso ya concedido, prioriza las prendas cuyo metadato `clima` coincide y
/// completa con disponibles; si no hay permiso o falla la lectura, muestra
/// «Clima no disponible» y elige tres disponibles. «Usar hoy» delega en la
/// pantalla, que abre el asistente con esa prenda como ancla.
class PercheroDelDia extends StatefulWidget {
  const PercheroDelDia({
    super.key,
    this.garments = const <Garment>[],
    this.onUsarHoy,
    this.locationProvider,
    this.weatherFetcher,
  });

  /// Prendas de la sesión. La pantalla pasa las activas y disponibles; el
  /// widget vuelve a comprobarlo para no mostrar una prenda no disponible.
  final List<Garment> garments;

  /// Abre el asistente con la prenda elegida como ancla. Sin callback el botón
  /// no navega: nunca imprime ni finge una acción.
  final ValueChanged<Garment>? onUsarHoy;

  /// Inyectables para probar la degradación sin permisos reales.
  final LocationProvider? locationProvider;
  final WeatherFetcher? weatherFetcher;

  @override
  State<PercheroDelDia> createState() => _PercheroDelDiaState();
}

/// Estado honesto de la lectura de clima del perchero.
enum _ClimaPerchero { consultando, disponible, noDisponible }

class _PercheroDelDiaState extends State<PercheroDelDia> {
  static const int _maximo = 3;

  late final LocationProvider _ubicacion;
  late final WeatherFetcher _clima;

  _ClimaPerchero _estadoClima = _ClimaPerchero.consultando;
  String? _climaId;
  bool _consultaHecha = false;
  bool _consultaEnCurso = false;

  @override
  void initState() {
    super.initState();
    // Sin proveedor explícito se reutiliza el servicio real; el adaptador solo
    // consulta si el permiso YA estaba concedido (no abre el diálogo del
    // sistema al entrar al armario).
    _ubicacion = widget.locationProvider ?? const _UbicacionConPermisoPrevio();
    _clima = widget.weatherFetcher ?? WeatherService();
    _quizasConsultarClima();
  }

  @override
  void didUpdateWidget(covariant PercheroDelDia oldWidget) {
    super.didUpdateWidget(oldWidget);
    // El armario carga de forma asíncrona: la primera lista puede llegar vacía
    // y la consulta se pospone hasta tener prendas reales.
    if (!identical(oldWidget.garments, widget.garments)) {
      _quizasConsultarClima();
    }
  }

  /// Lista defensiva: solo prendas propias activas y disponibles, sin duplicar.
  List<Garment> _disponiblesDe(List<Garment> garments) {
    final vistos = <String>{};
    final resultado = <Garment>[];
    for (final prenda in garments) {
      if (!prenda.activa || !prenda.estaDisponible) {
        continue;
      }
      if (vistos.add(prenda.id)) {
        resultado.add(prenda);
      }
    }
    return resultado;
  }

  void _quizasConsultarClima() {
    if (_consultaHecha || _consultaEnCurso) {
      return;
    }
    if (_disponiblesDe(widget.garments).isEmpty) {
      return;
    }
    _consultaEnCurso = true;
    _cargarClima();
  }

  Future<void> _cargarClima() async {
    try {
      final ubicacion = await _ubicacion.ubicacionBajoDemanda();
      if (!mounted) {
        return;
      }
      if (!ubicacion.ok) {
        _finalizarClima(null);
        return;
      }
      final latitud = ubicacion.latitud;
      final longitud = ubicacion.longitud;
      if (latitud == null || longitud == null) {
        _finalizarClima(null);
        return;
      }
      final lectura = await _clima.obtenerClima(
        latitud: latitud,
        longitud: longitud,
      );
      if (!mounted) {
        return;
      }
      final id = lectura == null
          ? null
          : WeatherNormalizer.normalizar(
              temperatura: lectura.temperatura,
              precipitacion: lectura.precipitacion,
              codigoWmo: lectura.codigoWmo,
            );
      _finalizarClima(id);
    } catch (_) {
      // Cualquier fallo (red, permisos, plugin) degrada sin inventar clima.
      _finalizarClima(null);
    }
  }

  void _finalizarClima(String? climaId) {
    _consultaHecha = true;
    _consultaEnCurso = false;
    if (!mounted) {
      return;
    }
    setState(() {
      _climaId = climaId;
      _estadoClima = climaId == null
          ? _ClimaPerchero.noDisponible
          : _ClimaPerchero.disponible;
    });
  }

  /// Tres prendas reales. Con clima, primero las compatibles por metadato
  /// `clima` y después el resto de disponibles; nunca repite ni inventa.
  List<Garment> get _seleccionadas {
    final disponibles = _disponiblesDe(widget.garments);
    final climaId = _climaId;
    if (climaId == null) {
      return disponibles.take(_maximo).toList(growable: false);
    }
    final compatibles = <Garment>[];
    final resto = <Garment>[];
    for (final prenda in disponibles) {
      if (MetadataMatcher.coincideClima(prenda, climaId)) {
        compatibles.add(prenda);
      } else {
        resto.add(prenda);
      }
    }
    return <Garment>[
      ...compatibles,
      ...resto,
    ].take(_maximo).toList(growable: false);
  }

  String get _textoClima {
    switch (_estadoClima) {
      case _ClimaPerchero.consultando:
        return 'Consultando el clima…';
      case _ClimaPerchero.disponible:
        return 'Clima de hoy: ${GenerationOptions.etiquetaClima(_climaId ?? '')}';
      case _ClimaPerchero.noDisponible:
        return 'Clima no disponible';
    }
  }

  @override
  Widget build(BuildContext context) {
    final seleccionadas = _seleccionadas;
    return Semantics(
      container: true,
      label: 'Perchero del día, prendas disponibles de tu armario',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              'Perchero del día',
              style: TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontSize: 21,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 2),
          if (seleccionadas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                _textoClima,
                key: const ValueKey<String>('perchero-clima'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateColors.oldMoneyMuted,
                  height: 1.2,
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (seleccionadas.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2, vertical: 12),
              child: Text(
                'Aún no tienes prendas disponibles para el perchero.',
                key: ValueKey<String>('perchero-vacio'),
                style: TextStyle(
                  fontSize: 13,
                  color: StyleMateColors.oldMoneyMuted,
                  height: 1.3,
                ),
              ),
            )
          else
            SizedBox(
              height: 238,
              child: ListView.builder(
                key: const ValueKey<String>('perchero-lista'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                itemCount: seleccionadas.length,
                itemBuilder: (context, index) {
                  final esUltima = index == seleccionadas.length - 1;
                  return Padding(
                    padding: EdgeInsets.only(right: esUltima ? 2 : 12),
                    child: _PercheroCard(
                      garment: seleccionadas[index],
                      index: index,
                      onUsarHoy: widget.onUsarHoy,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PercheroCard extends StatelessWidget {
  const _PercheroCard({
    required this.garment,
    required this.index,
    this.onUsarHoy,
  });

  final Garment garment;
  final int index;
  final ValueChanged<Garment>? onUsarHoy;

  String get _etiqueta => garment.nombreEtiqueta ?? garment.categoria;

  /// Color real en palabras: nombre guardado, luego color dominante y, si solo
  /// hay un valor técnico, una etiqueta aproximada de la muestra. Sin datos,
  /// «Sin color» (nunca un color inventado).
  String get _colorTexto {
    final nombre = nombreColorVisible(garment.color);
    if (nombre.isNotEmpty) {
      return nombre;
    }
    final dominante = nombreColorVisible(garment.colorDominante);
    if (dominante.isNotEmpty) {
      return dominante;
    }
    final tieneValor =
        (garment.color ?? '').trim().isNotEmpty ||
        (garment.colorDominante ?? '').trim().isNotEmpty;
    if (tieneValor) {
      return nombreColorAproximado(
        muestraColorPrenda(garment.color, garment.colorDominante),
      );
    }
    return 'Sin color';
  }

  @override
  Widget build(BuildContext context) {
    final colorTexto = _colorTexto;
    final muestra = muestraColorPrenda(garment.color, garment.colorDominante);
    return Semantics(
      container: true,
      label: '$_etiqueta, color $colorTexto, disponible',
      child: Container(
        key: ValueKey<String>('perchero-card-$index'),
        width: 150,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.4),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: StyleMateColors.oldMoneyText.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 108,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: StyleMatePhoto(
                  imageUrl: garment.photoUrl,
                  semanticLabel: 'Foto de $_etiqueta',
                  cacheWidth: 300,
                  backgroundColor: StyleMateColors.oldMoneyPhotoBackground,
                  emptyLabel: 'Sin foto',
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _etiqueta,
              key: ValueKey<String>('perchero-nombre-$index'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: muestra,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    colorTexto,
                    key: ValueKey<String>('perchero-color-$index'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: StyleMateColors.oldMoneyMuted,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            SizedBox(
              height: 44,
              child: Material(
                color: StyleMateColors.oldMoneyGold,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  key: ValueKey<String>('perchero-usar-hoy-$index'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: onUsarHoy == null ? null : () => onUsarHoy!(garment),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        flutter.Icons.checkroom,
                        size: 16,
                        color: Colors.white,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Usar hoy',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Permiso de ubicación sin solicitud: reutiliza [GeolocatorLocationProvider]
/// solo cuando el permiso ya fue concedido en otra pantalla. El perchero nunca
/// abre el diálogo del sistema al entrar al armario; si no hay permiso se
/// informa «Clima no disponible» y se eligen prendas disponibles.
class _UbicacionConPermisoPrevio implements LocationProvider {
  const _UbicacionConPermisoPrevio();

  static const GeolocatorLocationProvider _real = GeolocatorLocationProvider();

  @override
  Future<LocationResult> ubicacionBajoDemanda() async {
    try {
      final permiso = await Geolocator.checkPermission();
      if (permiso != LocationPermission.always &&
          permiso != LocationPermission.whileInUse) {
        return const LocationResult(status: LocationStatus.denegada);
      }
    } catch (_) {
      return const LocationResult(status: LocationStatus.error);
    }
    return _real.ubicacionBajoDemanda();
  }
}
