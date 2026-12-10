import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

/// Encabezado de «Mi armario» (TASK-159, rediseño Old Money TASK-176).
///
/// Logo oficial (TASK-200: ancho común 84, sin wordmark) + píldora «Estilista
/// IA», título grande y el contador real de prendas que entrega la pantalla.
/// Solo presentación: no consulta datos ni cambia filtros; la píldora delega en
/// el asistente que ya existe mediante [onAbrirEstilista].
class WardrobeHeader extends StatelessWidget {
  const WardrobeHeader({
    super.key,
    required this.total,
    required this.disponibles,
    this.onAbrirEstilista,
  });

  /// Prendas propias activas del armario.
  final int total;

  /// De esas prendas, las que están disponibles para vestir.
  final int disponibles;

  /// Abre el asistente de estilo existente con el armario actual.
  final VoidCallback? onAbrirEstilista;

  /// `X prendas · Y disponibles` solo si hay alguna no disponible; si todas
  /// están disponibles, un único total. Se respeta el singular.
  String get contador {
    final prendas = total == 1 ? '1 prenda' : '$total prendas';
    if (total <= disponibles) {
      return prendas;
    }
    final libres = disponibles == 1
        ? '1 disponible'
        : '$disponibles disponibles';
    return '$prendas · $libres';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      label: 'Mi armario. $contador',
      child: Container(
        width: double.infinity,
        color: StyleMateColors.oldMoneyBackground,
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                // Logo oficial existente: nunca un icono sustituto. TASK-200:
                // mismo ancho 84 que Inicio y Perfil, sin el wordmark.
                const StyleMateLogo(width: 84),
                const SizedBox(width: 8),
                // TASK-199: a 320 dp con fuente ampliada la píldora se recorta
                // en vez de desbordar la fila.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _EstilistaIaPill(onTap: onAbrirEstilista),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Mi armario',
              style: TextStyle(
                fontFamily: StyleMateTypography.fontDisplay,
                fontSize: 34,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              contador,
              key: const ValueKey<String>('wardrobe-contador'),
              style: const TextStyle(
                fontFamily: StyleMateTheme.kFontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: StyleMateColors.oldMoneyMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Píldora «Estilista IA» con el diseño de Inicio (`home_estilista_pill`,
/// unificado en TASK-199): fondo dorado suave, borde dorado, icono de 16 px y
/// texto sin emoji. Es solo el acceso visual al asistente existente; no crea
/// conversación ni lógica propia.
class _EstilistaIaPill extends StatelessWidget {
  const _EstilistaIaPill({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Abrir Estilista IA',
      child: Material(
        color: StyleMateColors.oldMoneyGoldSoft,
        shape: StadiumBorder(
          side: BorderSide(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.7),
          ),
        ),
        child: InkWell(
          key: const ValueKey<String>('wardrobe-estilista-ia'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.auto_awesome,
                    size: 16,
                    color: StyleMateColors.oldMoneyText,
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Estilista IA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: StyleMateColors.oldMoneyText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
