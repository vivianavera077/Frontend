// Componentes M7 reutilizables sobre el sistema de diseño centralizado.
// Cifras reales, sin color como única información y sin estilos paralelos.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_kpi_card.dart';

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
  const StatsEncabezado({
    super.key,
    required this.titulo,
    required this.detalle,
  });

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$titulo. $detalle',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          titulo,
          key: ValueKey<String>('seccion-$titulo'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 2),
        Text(detalle, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
      ],
    ),
  );
}

/// Glosario desplegable con definiciones literales.
class StatsGlosario extends StatelessWidget {
  const StatsGlosario({super.key});

  static const List<(String, String)> definiciones = <(String, String)>[
    (
      'Uso real',
      'Un uso real es un evento que confirmaste: usaste ese outfit. '
          'Guardarlo o planificarlo no cuenta como uso.',
    ),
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
      'Prenda menos usada',
      'La prenda con menos usos confirmados en el periodo. También aparecen '
          'las que tienen cero usos.',
    ),
    (
      'Color registrado',
      'El color que guardaste en una prenda de tu armario. Cuenta una vez por '
          'prenda, la hayas usado o no.',
    ),
    (
      'Color usado',
      'El color de una prenda que aparece en un uso confirmado del periodo. '
          'Solo cuenta si hay un uso real.',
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
