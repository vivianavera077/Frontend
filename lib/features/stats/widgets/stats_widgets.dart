// Componentes M7 reutilizables sobre el sistema de diseño centralizado.
// Cifras reales, sin color como única información y sin estilos paralelos.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_kpi_card.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

/// Compatibilidad con los nombres visibles de M7.
class StatsTarjeta extends StatelessWidget {
  const StatsTarjeta({
    super.key,
    required this.titulo,
    required this.valor,
    required this.contexto,
    this.etiquetaTotal,
    this.clave,
  });

  final String titulo;
  final String valor;
  final String contexto;
  final String? etiquetaTotal;
  final String? clave;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: clave == null ? null : ValueKey<String>(clave!),
      child: StyleMateKpiCard(
        title: titulo,
        value: valor,
        description: <String?>[
          contexto,
          etiquetaTotal,
        ].whereType<String>().where((part) => part.isNotEmpty).join(' '),
      ),
    );
  }
}

/// Encabezado de grupo. El rótulo de inventario se repite en cada tarjeta para
/// que no dependa de una nota lejana al cambiar el filtro (RF-707).
class StatsEncabezado extends StatelessWidget {
  const StatsEncabezado({super.key, required this.titulo, this.detalle = ''});

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    final visible = detalle.trim();
    return Semantics(
      container: true,
      label: visible.isEmpty ? titulo : '$titulo. $visible',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Text(
            titulo,
            key: ValueKey<String>('seccion-$titulo'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (visible.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(visible, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Cifra principal del armario actual (TASK-130). Es la métrica más grande de
/// la pestaña: no depende del periodo y se lee antes que los outfits guardados.
class StatsPrendasActuales extends StatelessWidget {
  const StatsPrendasActuales({super.key, required this.cantidad});

  final int cantidad;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Prendas actuales, $cantidad',
      child: StyleMateCard(
        color: StyleMateTheme.secondary,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prendas actuales',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$cantidad',
                    style: StyleMateTypography.typeDisplayXL.copyWith(
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              flutter.Icons.checkroom,
              size: 20,
              color: StyleMateTheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Hasta [maximo] prendas sin ningún uso confirmado. La ventana rota según el
/// día civil local para que la selección cambie cada día sin usar azar: dos
/// consultas del mismo día muestran lo mismo y el orden es reproducible.
List<UsoPrenda> prendasMenosUsadasDelDia(
  List<UsoPrenda> prendas, {
  required DateTime dia,
  int maximo = 3,
}) {
  final sinUso = prendas.where((prenda) => prenda.usos == 0).toList()
    ..sort((a, b) => a.garmentId.compareTo(b.garmentId));
  if (sinUso.isEmpty) {
    return const <UsoPrenda>[];
  }
  final indice = (dia.year * 372 + dia.month * 31 + dia.day) % sinUso.length;
  final rotadas = <UsoPrenda>[
    ...sinUso.sublist(indice),
    ...sinUso.sublist(0, indice),
  ];
  return List<UsoPrenda>.unmodifiable(rotadas.take(maximo));
}

/// Tarjeta destacada Old Money de una prenda (TASK-187).
///
/// Muestra la foto real resuelta por el inventario propio; si no hay foto dibuja
/// un marcador con la inicial del nombre (o un icono) y nunca inventa una
/// imagen. Los usos van subrayados para que el número sea el protagonista. Sin
/// prenda se informa con texto honesto en lugar de rellenar con ceros supuestos.
class StatsPrendaDestacada extends StatelessWidget {
  const StatsPrendaDestacada({
    super.key,
    required this.clave,
    required this.titulo,
    required this.nombre,
    required this.usos,
    required this.foto,
    required this.vacio,
  });

  /// Prefijo de las claves estables de la tarjeta (`-usos`, `-inicial`).
  final String clave;
  final String titulo;
  final String? nombre;
  final int? usos;
  final String? foto;
  final String vacio;

  static const double _ladoRetrato = 72;

  @override
  Widget build(BuildContext context) {
    final nombreVisible = nombre?.trim() ?? '';
    final tiene = nombreVisible.isNotEmpty && usos != null;
    final usosTexto = usos == null ? '' : '$usos ${usos == 1 ? 'uso' : 'usos'}';
    return Semantics(
      container: true,
      label: tiene
          ? '$titulo. $nombreVisible, $usosTexto en el periodo.'
          : '$titulo. $vacio',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              titulo,
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: StyleMateColors.oldMoneyText,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),
            Center(child: _retrato(tiene ? nombreVisible : '')),
            const SizedBox(height: 10),
            if (!tiene)
              Text(
                vacio,
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateColors.oldMoneyMuted,
                  height: 1.35,
                ),
              )
            else ...[
              Text(
                nombreVisible,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: StyleMateColors.oldMoneyText,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                usosTexto,
                key: ValueKey<String>('$clave-usos'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StyleMateColors.oldMoneyText,
                  height: 1.3,
                  decoration: TextDecoration.underline,
                  decorationColor: StyleMateColors.oldMoneyGold,
                  decorationThickness: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _retrato(String nombre) {
    final url = foto?.trim() ?? '';
    if (url.isNotEmpty) {
      return SizedBox(
        width: _ladoRetrato,
        height: _ladoRetrato,
        child: StyleMatePhoto(
          imageUrl: url,
          semanticLabel: 'Foto de ${nombre.isEmpty ? 'la prenda' : nombre}',
          cacheWidth: (_ladoRetrato * 2).round(),
          borderRadius: _ladoRetrato / 2,
          backgroundColor: StyleMateColors.oldMoneyPhotoBackground,
          emptyLabel: 'Sin foto',
        ),
      );
    }
    final inicial = nombre.isEmpty
        ? null
        : nombre.substring(0, 1).toUpperCase();
    return Container(
      width: _ladoRetrato,
      height: _ladoRetrato,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: StyleMateColors.oldMoneyGoldSoft,
        shape: BoxShape.circle,
        border: Border.all(color: StyleMateColors.oldMoneyGold, width: 1.2),
      ),
      child: inicial == null
          ? const Icon(
              flutter.Icons.checkroom,
              size: 26,
              color: StyleMateColors.oldMoneyText,
            )
          : Text(
              inicial,
              key: ValueKey<String>('$clave-inicial'),
              style: const TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1,
              ),
            ),
    );
  }
}

/// Glosario desplegable con definiciones literales de las métricas visibles.
class StatsGlosario extends StatelessWidget {
  const StatsGlosario({super.key});

  static const List<(String, String)> definiciones = <(String, String)>[
    (
      'Outfit guardado',
      'Una combinación que decidiste conservar. Puede no haberse usado nunca.',
    ),
    (
      'Outfit planificado',
      'Le asignaste una fecha. Sigue siendo un plan: no suma usos hasta que '
          'confirmas que lo usaste.',
    ),
    (
      'Prenda más usada',
      'La prenda que aparece en más usos confirmados del periodo.',
    ),
    (
      'Prenda menos usada',
      'Prendas sin ningún uso confirmado en el periodo. Se muestran hasta '
          'tres y la selección cambia cada día.',
    ),
    (
      'Rotación',
      'Outfits usados distintos entre outfits guardados, por 100. '
          'Si no hay guardados, la rotación es 0 %.',
    ),
    (
      'Usados distintos y registros',
      'Distintos cuenta cada outfit una sola vez; registros cuenta cada día '
          'en que confirmaste un uso.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Material(
        color: StyleMateTheme.complementary,
        child: ExpansionTile(
          key: const ValueKey<String>('stats-glosario'),
          initiallyExpanded: false,
          leading: const Icon(
            flutter.Icons.help_outline,
            color: StyleMateTheme.primary,
            size: 20,
          ),
          title: Text(
            '¿Qué significan estas cifras?',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          iconColor: StyleMateTheme.primary,
          collapsedIconColor: StyleMateTheme.primary,
          children: [
            for (final definicion in definiciones)
              Semantics(
                container: true,
                label: '${definicion.$1}. ${definicion.$2}',
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        definicion.$1,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        definicion.$2,
                        style: Theme.of(context).textTheme.bodySmall,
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
