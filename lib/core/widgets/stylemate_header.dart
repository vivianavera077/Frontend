import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

/// Cabecera editorial única, sin duplicar título, subtítulo ni logo.
class StyleMateHeader extends StatelessWidget {
  const StyleMateHeader({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.showLogo = false,
    this.leading,
    this.trailing,
    this.centerTitle = true,
  });

  final String title;
  final String? kicker;
  final String? subtitle;
  final bool showLogo;
  final Widget? leading;
  final Widget? trailing;
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textAlign = centerTitle ? TextAlign.center : TextAlign.start;
    final crossAxis = centerTitle
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;
    final visibleKicker = kicker?.trim();
    final visibleSubtitle = subtitle?.trim();
    final normalizedTitle = title.trim().toLowerCase();

    return Semantics(
      container: true,
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: StyleMateTheme.spaceL16),
        child: Column(
          crossAxisAlignment: crossAxis,
          children: <Widget>[
            if (showLogo) ...<Widget>[
              const StyleMateLogo(width: 156),
              const SizedBox(height: StyleMateTheme.spaceL16),
            ],
            if (leading != null || trailing != null)
              Padding(
                padding: const EdgeInsets.only(bottom: StyleMateTheme.spaceS8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    if (leading != null) Flexible(child: leading!),
                    const Spacer(),
                    if (trailing != null) Flexible(child: trailing!),
                  ],
                ),
              ),
            if (visibleKicker != null &&
                visibleKicker.isNotEmpty &&
                visibleKicker.toLowerCase() != normalizedTitle) ...<Widget>[
              Text(
                visibleKicker,
                textAlign: textAlign,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: StyleMateTheme.spaceXs4),
            ],
            Text(
              title,
              textAlign: textAlign,
              softWrap: true,
              style: theme.textTheme.headlineSmall,
            ),
            if (visibleSubtitle != null &&
                visibleSubtitle.isNotEmpty &&
                visibleSubtitle.toLowerCase() != normalizedTitle) ...<Widget>[
              const SizedBox(height: StyleMateTheme.spaceS8),
              Text(
                visibleSubtitle,
                textAlign: textAlign,
                softWrap: true,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
