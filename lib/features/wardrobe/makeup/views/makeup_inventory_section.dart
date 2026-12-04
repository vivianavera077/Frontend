// `flutter.Icons` evita el glifo incorrecto de `material_ui` (TASK-009).
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
// Las fotos usan el componente core y URLs firmadas ya autorizadas.
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_overlays.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';

/// Sección «Mi maquillaje» del guardarropa (AMM-01/03/04).
///
/// Muestra SOLO productos propios con fotos firmadas; la baja es lógica y se
/// confirma antes de pedirla. Nunca muestra fotos de otras cuentas, rutas de
/// Storage ni cámara facial. No modifica el inventario de prendas de M2.
class MakeupInventorySection extends StatefulWidget {
  const MakeupInventorySection({
    super.key,
    required this.viewModel,
    required this.abrirFormulario,
  });

  final MakeupInventoryViewModel viewModel;

  /// Abre P14B-equivalente de maquillaje; devuelve `true` si se guardó algo.
  final Future<bool?> Function(MakeupProduct? producto) abrirFormulario;

  @override
  State<MakeupInventorySection> createState() => _MakeupInventorySectionState();
}

class _MakeupInventorySectionState extends State<MakeupInventorySection> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    widget.viewModel.load();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _abrir(MakeupProduct? producto) async {
    final guardado = await widget.abrirFormulario(producto);
    if (guardado == true && mounted) {
      await widget.viewModel.load();
    }
  }

  Future<void> _confirmarBaja(MakeupProduct producto) async {
    final confirmado = await showStyleMateConfirmDialog(
      context: context,
      title: '¿Dar de baja este producto?',
      message:
          'Seguirá en tu historial y su foto permanecerá en tu almacenamiento '
          'privado. Solo dejará de mostrarse en tu maquillaje activo.',
      confirmLabel: 'Dar de baja',
      destructive: true,
      confirmKey: const ValueKey<String>('makeup-baja-confirmar'),
    );
    if (confirmado == true && mounted) {
      await widget.viewModel.darDeBaja(producto);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Mi maquillaje, inventario privado',
      child: ConstrainedBox(
        key: const ValueKey<String>('makeup-section'),
        constraints: BoxConstraints(
          maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
        ),
        child: StyleMateCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    flutter.Icons.palette_outlined,
                    size: 20,
                    color: StyleMateTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Mi maquillaje',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Solo tú ves tus productos y sus fotos. La sugerencia de '
                'maquillaje siempre es opcional.',
                style: TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              StyleMateButton(
                key: const ValueKey<String>('makeup-nuevo'),
                label: '+ Añadir producto',
                onPressed: () => _abrir(null),
              ),
              const SizedBox(height: 12),
              _buildContenido(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContenido() {
    final vm = widget.viewModel;
    switch (vm.status) {
      case MakeupInventoryStatus.loading:
        return Semantics(
          label: 'Cargando tu maquillaje',
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: StyleMateTheme.primary),
            ),
          ),
        );
      case MakeupInventoryStatus.error:
        return AuthCard(
          error: true,
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  vm.mensajeError ?? 'No pudimos cargar tu maquillaje.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                StyleMateButton(
                  key: const ValueKey<String>('makeup-reintentar'),
                  label: 'Reintentar',
                  onPressed: vm.reintentar,
                ),
              ],
            ),
          ),
        );
      case MakeupInventoryStatus.empty:
        return AuthCard(
          child: Semantics(
            container: true,
            label: 'Tu maquillaje está vacío',
            child: const Column(
              children: [
                Icon(
                  flutter.Icons.brush,
                  size: 36,
                  color: StyleMateTheme.primary,
                ),
                SizedBox(height: 8),
                Text(
                  'Aún no registras maquillaje propio',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Puedes añadir labiales, sombras u otros productos con su '
                  'foto y color elegido por ti.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      case MakeupInventoryStatus.ready:
        return _buildLista();
    }
  }

  Widget _buildLista() {
    final vm = widget.viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Filtros de maquillaje',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final categoria in MakeupProduct.categorias)
                StyleMateCatalogChip(
                  value: 'makeup-filtro-$categoria',
                  label: _etiqueta(categoria),
                  selected: vm.categoria == categoria,
                  onSelected: (_) => vm.setCategoria(
                    vm.categoria == categoria ? null : categoria,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: Semantics(
            label: 'Mostrar solo productos activos',
            child: FilterChip(
              key: const ValueKey<String>('makeup-solo-activos'),
              label: const Text('Solo activos'),
              selected: vm.soloActivos,
              onSelected: vm.setSoloActivos,
              showCheckmark: true,
              checkmarkColor: StyleMateTheme.primary,
              selectedColor: StyleMateTheme.secondary,
              side: const BorderSide(color: StyleMateTheme.primary),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (vm.productos.isEmpty)
          const AuthCard(
            child: Text(
              'No hay productos con estos filtros. Prueba con otra categoría '
              'o muestra también los que están de baja.',
              style: TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          )
        else
          for (final producto in vm.productos) ...[
            _buildTarjeta(producto),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildTarjeta(MakeupProduct producto) {
    final vm = widget.viewModel;
    return AuthCard(
      child: Semantics(
        container: true,
        label:
            '${producto.categoriaEtiqueta} ${producto.nombre}. '
            '${producto.disponibilidadEtiqueta}. '
            '${producto.activa ? 'Activo' : 'De baja'}.',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: producto.fotoUrl == null
                  ? _swatch(producto)
                  : StyleMatePhoto(
                      imageUrl: producto.fotoUrl,
                      semanticLabel: 'Foto de ${producto.nombre}',
                      cacheWidth: 128,
                      fallback: _swatch(producto),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    producto.nombre,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${producto.categoriaEtiqueta}'
                    '${producto.color == null ? '' : ' · ${producto.color}'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StyleMateTheme.muted,
                    ),
                  ),
                  if (producto.tonoPrincipal != null)
                    Text(
                      'Tono: ${producto.tonoPrincipal}'
                      '${producto.tonos.length > 1 ? ' (+${producto.tonos.length - 1})' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: StyleMateTheme.disabledBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      producto.activa
                          ? producto.disponibilidadEtiqueta
                          : 'De baja',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: StyleMateTheme.primaryDark,
                      ),
                    ),
                  ),
                  if (!producto.activa)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Su foto se conserva en tu almacenamiento privado.',
                        style: TextStyle(
                          fontSize: 11,
                          color: StyleMateTheme.muted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          key: ValueKey<String>('makeup-editar-${producto.id}'),
                          icon: const Icon(
                            flutter.Icons.edit_outlined,
                            size: 16,
                            color: StyleMateTheme.primary,
                          ),
                          label: const Text('Editar'),
                          onPressed: () => _abrir(producto),
                        ),
                      ),
                      SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          key: ValueKey<String>('makeup-baja-${producto.id}'),
                          icon: const Icon(
                            flutter.Icons.archive_outlined,
                            size: 16,
                            color: StyleMateTheme.primary,
                          ),
                          label: const Text('Dar de baja'),
                          onPressed: producto.activa
                              ? () => _confirmarBaja(producto)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 48,
                    child: Semantics(
                      label: 'Disponibilidad de ${producto.nombre}',
                      // AuthCard pinta un DecoratedBox: el ListTile necesita
                      // su propio Material para que el ripple no se oculte.
                      child: Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          key: ValueKey<String>(
                            'makeup-disponibilidad-${producto.id}',
                          ),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Disponible',
                            style: TextStyle(
                              fontSize: 12,
                              color: StyleMateTheme.contrast,
                            ),
                          ),
                          value: producto.estaDisponible,
                          activeThumbColor: StyleMateTheme.primary,
                          onChanged: vm.guardando || !producto.activa
                              ? null
                              : (valor) => vm.cambiarDisponibilidad(
                                  producto,
                                  disponible: valor,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _swatch(MakeupProduct producto) {
    Color color = StyleMateTheme.secondary;
    if (producto.colorHex != null) {
      try {
        color = Color(
          int.parse('FF${producto.colorHex!.substring(1)}', radix: 16),
        );
      } catch (_) {
        color = StyleMateTheme.secondary;
      }
    }
    return Container(
      color: color,
      alignment: Alignment.center,
      child: Icon(flutter.Icons.brush, color: StyleMateTheme.primary, size: 22),
    );
  }

  String _etiqueta(String categoria) {
    return MakeupProduct(
      id: '',
      nombre: categoria,
      categoria: categoria,
    ).categoriaEtiqueta;
  }
}
