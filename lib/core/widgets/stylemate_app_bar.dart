import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// AppBar editorial, con título único y acciones visibles.
class StyleMateAppBar extends StatelessWidget implements PreferredSizeWidget {
  const StyleMateAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.bottom,
    this.centerTitle = false,
    this.toolbarHeight = 64,
    this.backgroundColor = StyleMateTheme.complementary,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool centerTitle;
  final double toolbarHeight;
  final Color backgroundColor;
  final bool automaticallyImplyLeading;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    namesRoute: true,
    child: AppBar(
      title: Text(title, softWrap: true),
      leading: leading,
      actions: actions,
      bottom: bottom,
      centerTitle: centerTitle,
      toolbarHeight: toolbarHeight,
      backgroundColor: backgroundColor,
      automaticallyImplyLeading: automaticallyImplyLeading,
    ),
  );

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + (bottom?.preferredSize.height ?? 0));
}
