import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Estructura segura, responsive y desplazable para pantallas nuevas.
class StyleMateScreen extends StatelessWidget {
  const StyleMateScreen({
    super.key,
    required this.child,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.padding = const EdgeInsets.all(StyleMateTheme.screenPadding),
    this.maxWidth = 412,
    this.scrollable = true,
    this.backgroundColor = StyleMateTheme.complementary,
  });

  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final EdgeInsetsGeometry padding;
  final double maxWidth;
  final bool scrollable;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: scrollable
            ? SingleChildScrollView(
                padding: padding,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: child,
              )
            : Padding(padding: padding, child: child),
      ),
    );

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      body: SafeArea(top: appBar == null, child: content),
      resizeToAvoidBottomInset: true,
    );
  }
}
