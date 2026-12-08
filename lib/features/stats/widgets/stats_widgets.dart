// Componentes M7 reutilizables sobre el sistema de diseño centralizado.
// Cifras reales, sin color como única información y sin estilos paralelos.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_kpi_card.dart';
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
