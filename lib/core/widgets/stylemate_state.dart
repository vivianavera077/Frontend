import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';

export 'package:stylemate/core/widgets/stylemate_empty_state.dart';
export 'package:stylemate/core/widgets/stylemate_error_state.dart';
export 'package:stylemate/core/widgets/stylemate_loading.dart';

/// Compatibilidad con `StyleMateLoadingState`; la implementación es `StyleMateLoading`.
class StyleMateLoadingState extends StatelessWidget {
  const StyleMateLoadingState({super.key, this.message = 'Cargando…'});

  final String message;

  @override
  Widget build(BuildContext context) => StyleMateLoading(message: message);
}
