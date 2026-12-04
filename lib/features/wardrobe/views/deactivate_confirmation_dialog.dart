import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/deactivate_view_model.dart';

/// P17 — Confirmar baja lógica (RF-211), alcanzable desde P11 y P15.
///
/// Diálogo modal que no se cierra al tocar fuera. El foco inicial está en
/// «Cancelar» (opción segura). Explica las consecuencias: conserva referencias
/// históricas, no borra fotos ni datos de otras cuentas y no inventa tablas de
/// módulos futuros. No ofrece borrado físico.
class DeactivateConfirmationDialog extends StatefulWidget {
  const DeactivateConfirmationDialog({super.key, required this.viewModel});

  final DeactivateViewModel viewModel;

  /// Abre P17 y devuelve `true` solo cuando la baja terminó con éxito.
  static Future<bool?> show(
    BuildContext context, {
    required GarmentService garmentService,
    required String uid,
    required Garment garment,
    VoidCallback? onMutated,
  }) {
    final viewModel = DeactivateViewModel(
      garmentService: garmentService,
      uid: uid,
      garment: garment,
      onMutated: onMutated,
    );
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeactivateConfirmationDialog(viewModel: viewModel),
    );
  }

  @override
  State<DeactivateConfirmationDialog> createState() =>
      _DeactivateConfirmationDialogState();
}

class _DeactivateConfirmationDialogState
    extends State<DeactivateConfirmationDialog> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    widget.viewModel.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    await widget.viewModel.confirm();
  }

  void _close(bool value) => Navigator.of(context).pop<bool>(value);

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return AlertDialog(
      key: const ValueKey<String>('deactivate-dialog'),
      backgroundColor: StyleMateTheme.complementary,
      title: Text(
        vm.isExito ? 'Prenda dada de baja' : '¿Dar de baja esta prenda?',
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.contrast,
        ),
      ),
      content: _buildContent(vm),
      actions: _buildActions(vm),
    );
  }

  Widget _buildContent(DeactivateViewModel vm) {
    if (vm.isExito) {
      return Semantics(
        liveRegion: true,
        child: const Text(
          WardrobeMessages.deactivateSuccess,
          key: ValueKey<String>('deactivate-success'),
          style: TextStyle(
            fontSize: 14,
            color: StyleMateTheme.muted,
            height: 1.5,
          ),
        ),
      );
    }
    if (vm.isBajando) {
      return Semantics(
        liveRegion: true,
        label: 'Dando de baja la prenda',
        child: Row(
          children: const [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: StyleMateTheme.primary,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Dando de baja la prenda…',
                style: TextStyle(fontSize: 14, color: StyleMateTheme.muted),
              ),
            ),
          ],
        ),
      );
    }
    if (vm.hasError) {
      return Semantics(
        liveRegion: true,
        child: Container(
          key: const ValueKey<String>('deactivate-error'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: StyleMateTheme.secondary,
            borderRadius: BorderRadius.circular(14),
            border: const Border(
              left: BorderSide(color: StyleMateTheme.primary, width: 4),
            ),
          ),
          child: Text(
            vm.errorMessage ?? WardrobeMessages.deactivateError,
            style: const TextStyle(
              fontSize: 14,
              color: StyleMateTheme.contrast,
              height: 1.5,
            ),
          ),
        ),
      );
    }
    return const Text(
      'La prenda dejará de aparecer en tu armario y no se ofrecerá como '
      'candidata ni como ancla en futuras recomendaciones. No se elimina: sus '
      'datos se conservan para referencias históricas futuras. No se borran '
      'datos de otras cuentas ni se cambia el estado de ninguna otra prenda.',
      key: ValueKey<String>('deactivate-consequences'),
      style: TextStyle(fontSize: 14, color: StyleMateTheme.muted, height: 1.5),
    );
  }

  List<Widget> _buildActions(DeactivateViewModel vm) {
    if (vm.isExito) {
      return <Widget>[
        TextButton(
          key: const ValueKey<String>('deactivate-return'),
          onPressed: () => _close(true),
          child: const Text('Volver al armario'),
        ),
      ];
    }
    if (vm.isBajando) {
      return const <Widget>[];
    }
    if (vm.hasError) {
      return <Widget>[
        TextButton(
          key: const ValueKey<String>('deactivate-cancel'),
          autofocus: true,
          onPressed: () => _close(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const ValueKey<String>('deactivate-retry'),
          onPressed: () => vm.retry(),
          child: const Text('Reintentar'),
        ),
      ];
    }
    return <Widget>[
      TextButton(
        key: const ValueKey<String>('deactivate-cancel'),
        autofocus: true,
        onPressed: () => _close(false),
        child: const Text('Cancelar'),
      ),
      TextButton(
        key: const ValueKey<String>('deactivate-confirm'),
        onPressed: _confirm,
        child: const Text('Confirmar baja'),
      ),
    ];
  }
}
