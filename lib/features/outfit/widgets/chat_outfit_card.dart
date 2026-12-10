// TASK-175: tarjeta de outfit del chat del Asistente de estilo.
// TASK-179: rediseño Old Money (título «Propuesta · N prendas», carrusel
// horizontal con nombre y color reales, acciones «Agendar» y «Cambiar»).
// TASK-198: la fecha reconocida se muestra en el botón, «Cambiar» pide otro
// look real a la pantalla y la tarjeta se abre a pantalla completa.
// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

/// Café oscuro de la referencia: acciones principales y burbuja de la usuaria.
const Color _cafeOscuro = Color(0xFF3E2723);

/// Pieza del outfit ya resuelta contra el armario de la sesión.
@immutable
class _PiezaResuelta {
  const _PiezaResuelta({
    required this.pieza,
    required this.prenda,
    required this.indice,
  });

  final OutfitDataPrenda pieza;
  final Garment prenda;

  /// Posición dentro de la lista recibida del backend.
  final int indice;
}

/// Tarjeta blanca del outfit sugerido por el backend (`outfit_data`).
///
/// Solo dibuja prendas que existan realmente en [armario]: un `garmentId`
/// desconocido se descarta sin inventar una foto ni un nombre. Las acciones
/// delegan en la pantalla (fecha y otro look) y la tarjeta nunca llama a la red.
class ChatOutfitCard extends StatefulWidget {
  const ChatOutfitCard({
    super.key,
    required this.outfit,
    required this.armario,
    this.temperatura,
    this.fechaReconocida,
    this.onElegirFecha,
    this.onCambiar,
  });

  /// Outfit recibido del backend; puede traer roles en cualquier orden.
  final OutfitData outfit;

  /// Prendas de la sesión autenticada, con sus fotos firmadas.
  final List<Garment> armario;

  /// Temperatura real en °C si ya se consultó el clima; si es `null` no se
  /// muestran grados inventados.
  final double? temperatura;

  /// Fecha civil reconocida en el último mensaje de la usuaria. Si es `null`,
  /// el botón pide elegirla; nunca se inventa una.
  final DateTime? fechaReconocida;

  /// Abre el calendario y fija la fecha en el ViewModel (lo hace la pantalla).
  final VoidCallback? onElegirFecha;

  /// Pide otra propuesta real: la pantalla envía «Otro look» al chat.
  final VoidCallback? onCambiar;

  @override
  State<ChatOutfitCard> createState() => _ChatOutfitCardState();
}

class _ChatOutfitCardState extends State<ChatOutfitCard> {
  late List<OutfitDataPrenda> _piezas;

  @override
  void initState() {
    super.initState();
    _piezas = List<OutfitDataPrenda>.of(widget.outfit.prendas);
  }

  @override
  void didUpdateWidget(ChatOutfitCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.outfit != oldWidget.outfit) {
      _piezas = List<OutfitDataPrenda>.of(widget.outfit.prendas);
    }
  }

  Garment? _prendaDe(String id) {
    for (final prenda in widget.armario) {
      if (prenda.id == id) {
        return prenda;
      }
    }
    return null;
  }

  /// Piezas reales ordenadas como las lee la interfaz: superior, inferior,
  /// vestido, calzado, chaqueta, accesorio y cartera. Se conserva el orden de
  /// llegada dentro del mismo rol.
  List<_PiezaResuelta> get _resueltas {
    final piezas = <_PiezaResuelta>[];
    for (var i = 0; i < _piezas.length; i++) {
      final pieza = _piezas[i];
      final prenda = _prendaDe(pieza.garmentId);
      if (prenda == null) {
        continue;
      }
      piezas.add(_PiezaResuelta(pieza: pieza, prenda: prenda, indice: i));
    }
    piezas.sort((a, b) {
      final rolA = OutfitEngine.rolDe(a.prenda);
      final rolB = OutfitEngine.rolDe(b.prenda);
      final ordenA = rolA?.orden ?? 99;
      final ordenB = rolB?.orden ?? 99;
      if (ordenA != ordenB) {
        return ordenA.compareTo(ordenB);
      }
      return a.indice.compareTo(b.indice);
    });
    return piezas;
  }

  String get _titulo {
    final total = _resueltas.length;
    final etiqueta = total == 1 ? 'prenda' : 'prendas';
    return 'Propuesta · $total $etiqueta';
  }

  /// Solo con temperatura real consultada: nunca se inventan grados.
  String? get _subtitulo {
    final temperatura = widget.temperatura;
    if (temperatura == null) {
      return null;
    }
    return 'Ideal para ${temperatura.round()}°C';
  }

  /// Vista a pantalla completa de la misma tarjeta: mismas fotos ampliadas,
  /// etiquetas, título y acciones. No consulta ni guarda datos nuevos.
  void _abrirVistaCompleta() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _VistaCompletaOutfit(
          resueltas: _resueltas,
          titulo: _titulo,
          subtitulo: _subtitulo,
          fechaReconocida: widget.fechaReconocida,
          onElegirFecha: widget.onElegirFecha,
          onCambiar: widget.onCambiar,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resueltas = _resueltas;
    final subtitulo = _subtitulo;
    return Semantics(
      container: true,
      label: <String>['Outfit sugerido: $_titulo', ?subtitulo].join('. '),
      hint: 'Toca la tarjeta para verla en grande',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _abrirVistaCompleta,
        child: Container(
          key: const ValueKey<String>('chat-outfit-tarjeta'),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: StyleMateColors.oldMoneyCream,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: StyleMateColors.oldMoneyGold),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.18),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (resueltas.isEmpty)
                const Text(
                  'Las prendas de este look ya no están en tu armario.',
                  key: ValueKey<String>('chat-outfit-sin-prendas'),
                  style: TextStyle(
                    fontSize: 13,
                    color: StyleMateColors.oldMoneyMuted,
                  ),
                )
              else
                SizedBox(
                  height: 128,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Tres piezas visibles; el resto se desplaza en horizontal.
                      final ancho = (constraints.maxWidth - 20) / 3;
                      return ListView.builder(
                        key: const ValueKey<String>('chat-outfit-fotos'),
                        scrollDirection: Axis.horizontal,
                        itemCount: resueltas.length,
                        itemBuilder: (context, index) {
                          final item = resueltas[index];
                          return Padding(
                            padding: EdgeInsets.only(
                              right: index == resueltas.length - 1 ? 0 : 10,
                            ),
                            child: _FotoPrenda(
                              key: ValueKey<String>(
                                'chat-outfit-foto-${item.prenda.id}',
                              ),
                              prenda: item.prenda,
                              ancho: ancho,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                _titulo,
                key: const ValueKey<String>('chat-outfit-titulo'),
                style: const TextStyle(
                  fontFamily: StyleMateTypography.fontDisplay,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: StyleMateColors.oldMoneyText,
                ),
              ),
              if (subtitulo != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitulo,
                  key: const ValueKey<String>('chat-outfit-subtitulo'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateColors.oldMoneyMuted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _AccionesOutfit(
                fechaReconocida: widget.fechaReconocida,
                onElegirFecha: widget.onElegirFecha,
                onCambiar: widget.onCambiar,
                claveFecha: 'chat-outfit-elegir-fecha',
                claveCambiar: 'chat-outfit-cambiar-prenda',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etiqueta corta en español de la fecha: «Agendar · Jue 17 dic» o, sin fecha
/// reconocida, «Elegir fecha». Nunca inventa una fecha.
String _etiquetaFecha(DateTime? fecha) {
  if (fecha == null) {
    return 'Elegir fecha';
  }
  return 'Agendar · ${_formatoFechaCorta(fecha)}';
}

const List<String> _diasCortos = <String>[
  'Lun',
  'Mar',
  'Mié',
  'Jue',
  'Vie',
  'Sáb',
  'Dom',
];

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

/// «Jue 17 dic»: día de la semana y mes abreviados, en español.
String _formatoFechaCorta(DateTime fecha) =>
    '${_diasCortos[fecha.weekday - 1]} ${fecha.day} '
    '${_mesesCortos[fecha.month - 1]}';

/// Acciones de la tarjeta, compartidas por la tarjeta y su vista completa.
class _AccionesOutfit extends StatelessWidget {
  const _AccionesOutfit({
    required this.fechaReconocida,
    required this.onElegirFecha,
    required this.onCambiar,
    required this.claveFecha,
    required this.claveCambiar,
  });

  final DateTime? fechaReconocida;
  final VoidCallback? onElegirFecha;
  final VoidCallback? onCambiar;
  final String claveFecha;
  final String claveCambiar;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: FilledButton(
            key: ValueKey<String>(claveFecha),
            onPressed: onElegirFecha,
            style: FilledButton.styleFrom(
              backgroundColor: _cafeOscuro,
              foregroundColor: StyleMateColors.oldMoneyCream,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            // A 320 dp la etiqueta completa se escala sin desbordar ni cortar
            // la fecha reconocida.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_etiquetaFecha(fechaReconocida)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            key: ValueKey<String>(claveCambiar),
            onPressed: onCambiar,
            style: OutlinedButton.styleFrom(
              foregroundColor: _cafeOscuro,
              side: const BorderSide(color: _cafeOscuro),
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Cambiar'),
          ),
        ),
      ],
    );
  }
}

/// Foto legible de una pieza con su etiqueta real: «● nombre · color».
///
/// La tarjeta la usa compacta; su vista completa la reutiliza con
/// [altoFoto] y [tamanoEtiqueta] mayores y un [prefijoClave] propio para no
/// duplicar claves mientras ambas están en el árbol.
class _FotoPrenda extends StatelessWidget {
  const _FotoPrenda({
    super.key,
    required this.prenda,
    required this.ancho,
    this.altoFoto = 92,
    this.tamanoEtiqueta = 11,
    this.prefijoClave = 'chat-outfit',
  });

  final Garment prenda;
  final double ancho;
  final double altoFoto;
  final double tamanoEtiqueta;
  final String prefijoClave;

  @override
  Widget build(BuildContext context) {
    final nombre = prenda.nombreEtiqueta?.trim();
    final etiqueta = nombre == null || nombre.isEmpty
        ? prenda.categoria
        : nombre;
    final color = prenda.color?.trim();
    final colorVisible = color == null || color.isEmpty
        ? prenda.colorDominante?.trim()
        : color;
    final muestra = muestraColorPrenda(
      prenda.color ?? prenda.colorDominante,
      prenda.colorDominante,
    );
    final detalle = colorVisible == null || colorVisible.isEmpty
        ? etiqueta
        : '$etiqueta · $colorVisible';
    return SizedBox(
      width: ancho,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: altoFoto,
            child: StyleMatePhoto(
              imageUrl: prenda.photoUrl,
              semanticLabel: 'Prenda del look: $detalle',
              fit: BoxFit.contain,
              backgroundColor: StyleMateColors.oldMoneyPhotoBackground,
              cacheWidth: 160,
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '● ',
                  style: TextStyle(color: muestra),
                ),
                TextSpan(
                  text: detalle,
                  style: const TextStyle(color: StyleMateColors.oldMoneyText),
                ),
              ],
            ),
            key: ValueKey<String>('$prefijoClave-etiqueta-${prenda.id}'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: tamanoEtiqueta, height: 1.2),
          ),
        ],
      ),
    );
  }
}

/// Vista a pantalla completa del outfit: las mismas piezas con foto ampliada,
/// sus etiquetas reales, el título y las acciones de fecha y cambio.
///
/// Es solo presentación: recibe todo resuelto y no consulta ni guarda nada.
class _VistaCompletaOutfit extends StatelessWidget {
  const _VistaCompletaOutfit({
    required this.resueltas,
    required this.titulo,
    required this.subtitulo,
    required this.fechaReconocida,
    required this.onElegirFecha,
    required this.onCambiar,
  });

  final List<_PiezaResuelta> resueltas;
  final String titulo;
  final String? subtitulo;
  final DateTime? fechaReconocida;
  final VoidCallback? onElegirFecha;
  final VoidCallback? onCambiar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey<String>('chat-outfit-vista-completa'),
      backgroundColor: StyleMateColors.oldMoneyBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const ValueKey<String>('chat-outfit-cerrar-vista'),
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      flutter.Icons.close,
                      color: StyleMateColors.oldMoneyText,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      titulo,
                      key: const ValueKey<String>('chat-outfit-vista-titulo'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: StyleMateTypography.fontDisplay,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: StyleMateColors.oldMoneyText,
                      ),
                    ),
                  ),
                  // Simetría con el botón de cerrar para centrar el título.
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (resueltas.isEmpty)
                      const Text(
                        'Las prendas de este look ya no están en tu armario.',
                        style: TextStyle(
                          fontSize: 13,
                          color: StyleMateColors.oldMoneyMuted,
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          // Dos piezas por fila, con la foto ampliada al ancho
                          // de cada celda; el resto baja en la misma página.
                          final ancho = (constraints.maxWidth - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 16,
                            children: <Widget>[
                              for (final item in resueltas)
                                _FotoPrenda(
                                  key: ValueKey<String>(
                                    'chat-outfit-vista-foto-${item.prenda.id}',
                                  ),
                                  prenda: item.prenda,
                                  ancho: ancho,
                                  altoFoto: ancho,
                                  tamanoEtiqueta: 13,
                                  prefijoClave: 'chat-outfit-vista',
                                ),
                            ],
                          );
                        },
                      ),
                    if (subtitulo != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        subtitulo!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: StyleMateColors.oldMoneyMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _AccionesOutfit(
                      fechaReconocida: fechaReconocida,
                      onElegirFecha: onElegirFecha,
                      onCambiar: onCambiar,
                      claveFecha: 'chat-outfit-vista-fecha',
                      claveCambiar: 'chat-outfit-vista-cambiar',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
