import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_spacing.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';

/// Sistema visual «Mesa de estilo viva»: editorial, privado y accesible.
///
/// La capa visual no cambia contratos, acciones ni persistencia. Se conservan
/// los nombres públicos anteriores y se añaden tokens semánticos nuevos.
class StyleMateTheme {
  StyleMateTheme._();

  // Identidad base, sin modo oscuro ni saturación adicional.
  static const Color primary = StyleMateColors.smPrimary;
  static const Color secondary = StyleMateColors.smLavender;
  static const Color tertiary = StyleMateColors.smGold;
  static const Color accent = StyleMateColors.smPink;
  static const Color complementary = StyleMateColors.smWhite;
  static const Color contrast = StyleMateColors.smDeepPurple;
  static const Color primaryDark = contrast;
  static const Color muted = StyleMateColors.textSecondary;
  static const Color error = StyleMateColors.destructive;
  static const Color disabledBackground = StyleMateColors.disabled;
  static const Color disabledForeground = StyleMateColors.disabledText;
  static const Color gradientEnd = primary;
  static const Color line = StyleMateColors.line;
  static const Color cardBorder = StyleMateColors.cardBorder;
  static const Color surfaceVariant = StyleMateColors.surfaceVariant;

  static const Color colorSuccess = StyleMateColors.success;
  static const Color colorOnSuccess = StyleMateColors.onSuccess;
  static const Color colorWarning = StyleMateColors.warning;
  static const Color colorOnWarning = StyleMateColors.onWarning;
  static const Color colorError = StyleMateColors.error;
  static const Color colorOnError = StyleMateColors.onError;
  static const Color colorAvailable = StyleMateColors.available;
  static const Color colorOnAvailable = StyleMateColors.onAvailable;
  static const Color colorLaundry = StyleMateColors.laundry;
  static const Color colorOnLaundry = StyleMateColors.onLaundry;
  static const Color colorBorrowed = StyleMateColors.borrowed;
  static const Color colorOnBorrowed = StyleMateColors.onBorrowed;
  static const Color colorSeasonal = StyleMateColors.seasonal;
  static const Color colorOnSeasonal = StyleMateColors.onSeasonal;
  static const Color colorArchived = StyleMateColors.archived;
  static const Color colorOnArchived = StyleMateColors.onArchived;

  // Escala base conservada + tokens `smSpacing`.
  static const double spaceXs4 = StyleMateSpacing.xs;
  static const double spaceS8 = StyleMateSpacing.sm;
  static const double spaceM12 = StyleMateSpacing.md;
  static const double spaceL16 = StyleMateSpacing.lg;
  static const double spaceXL24 = StyleMateSpacing.xxl;
  static const double spaceXXL32 = StyleMateSpacing.section;
  static const double screenPadding = StyleMateSpacing.screenPadding;
  static const double cardPadding = StyleMateSpacing.cardPadding;
  static const double minTapTarget = StyleMateSpacing.minTapTarget;

  static const double radiusXs8 = StyleMateSpacing.radiusSmall;
  static const double radiusM12 = StyleMateSpacing.radiusMedium;
  static const double radiusL14 = 14;
  static const double radiusXL16 = StyleMateSpacing.radiusLarge;
  static const double radiusSheet16 = radiusXL16;
  static const double radiusDialog20 = StyleMateSpacing.radiusXl + 1;
  static const double radiusSample8 = radiusXs8;
  static const double radiusPill = StyleMateSpacing.radiusFull;
  static const double borderWidth = StyleMateSpacing.border;
  static const double focusWidth = StyleMateSpacing.focus;
  static const double elevationCard = 0;
  static const double elevationSheet = 1;

  static const Duration motionFast = Duration(milliseconds: 150);
  static const Duration motionStandard = Duration(milliseconds: 200);
  static const Duration motionPage = Duration(milliseconds: 220);

  static const String kFontFamily = StyleMateTypography.fontBody;
  static const List<String> fontFamilyFallback =
      StyleMateTypography.fontFamilyFallback;

  static const ColorScheme lightScheme = ColorScheme.light(
    brightness: Brightness.light,
    primary: primary,
    onPrimary: StyleMateColors.onPrimary,
    primaryContainer: secondary,
    onPrimaryContainer: contrast,
    secondary: secondary,
    onSecondary: contrast,
    secondaryContainer: secondary,
    onSecondaryContainer: contrast,
    tertiary: tertiary,
    onTertiary: contrast,
    tertiaryContainer: secondary,
    onTertiaryContainer: contrast,
    error: error,
    onError: StyleMateColors.onError,
    errorContainer: StyleMateColors.destructiveSurface,
    onErrorContainer: StyleMateColors.onError,
    surface: complementary,
    onSurface: contrast,
    surfaceDim: secondary,
    surfaceBright: complementary,
    surfaceContainerLowest: complementary,
    surfaceContainerLow: StyleMateColors.surfaceEditorial,
    surfaceContainer: complementary,
    surfaceContainerHigh: secondary,
    surfaceContainerHighest: secondary,
    onSurfaceVariant: StyleMateColors.textSecondary,
    outline: line,
    outlineVariant: cardBorder,
    shadow: contrast,
    scrim: contrast,
    inverseSurface: contrast,
    onInverseSurface: complementary,
    inversePrimary: secondary,
  );

  static ThemeData light({bool reduceMotion = false}) {
    final textTheme = _textTheme();
    final roundedInput = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusXL16),
      borderSide: const BorderSide(color: line, width: borderWidth),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: lightScheme,
      scaffoldBackgroundColor: complementary,
      canvasColor: complementary,
      fontFamily: kFontFamily,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: reduceMotion
              ? const _StyleMateNoTransitionPageTransitionsBuilder()
              : const FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: reduceMotion
              ? const _StyleMateNoTransitionPageTransitionsBuilder()
              : const FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: reduceMotion
              ? const _StyleMateNoTransitionPageTransitionsBuilder()
              : const FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      splashFactory: InkSparkle.splashFactory,
      highlightColor: primary.withValues(alpha: 0.08),
      splashColor: primary.withValues(alpha: 0.12),
      hoverColor: primary.withValues(alpha: 0.06),
      focusColor: contrast.withValues(alpha: 0.12),
      appBarTheme: AppBarTheme(
        backgroundColor: complementary,
        foregroundColor: contrast,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: complementary,
        centerTitle: false,
        titleSpacing: StyleMateSpacing.md,
        toolbarHeight: 64,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: contrast, size: 24),
        shape: const Border(
          bottom: BorderSide(color: line, width: borderWidth),
        ),
      ),
      cardTheme: CardThemeData(
        color: complementary,
        surfaceTintColor: complementary,
        elevation: elevationCard,
        shadowColor: contrast.withValues(alpha: 0.08),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXL16),
          side: const BorderSide(color: cardBorder, width: borderWidth),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: complementary,
        selectedColor: secondary,
        disabledColor: StyleMateColors.disabled,
        checkmarkColor: contrast,
        labelStyle: textTheme.labelMedium?.copyWith(color: contrast),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(color: contrast),
        side: const BorderSide(color: line, width: borderWidth),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusPill),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        showCheckmark: true,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: complementary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: contrast),
        floatingLabelStyle: textTheme.bodyMedium?.copyWith(
          color: contrast,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: StyleMateColors.textSecondary,
        ),
        helperStyle: textTheme.bodySmall?.copyWith(
          color: StyleMateColors.textSecondary,
        ),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: error,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: contrast,
        suffixIconColor: contrast,
        border: roundedInput,
        enabledBorder: roundedInput,
        disabledBorder: roundedInput.copyWith(
          borderSide: const BorderSide(
            color: StyleMateColors.disabledBorder,
            width: borderWidth,
          ),
        ),
        focusedBorder: roundedInput.copyWith(
          borderSide: const BorderSide(color: contrast, width: focusWidth),
        ),
        errorBorder: roundedInput.copyWith(
          borderSide: const BorderSide(color: error, width: borderWidth),
        ),
        focusedErrorBorder: roundedInput.copyWith(
          borderSide: const BorderSide(color: error, width: focusWidth),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 16,
      ),
      iconTheme: const IconThemeData(color: contrast, size: 24),
      tabBarTheme: TabBarThemeData(
        labelColor: contrast,
        unselectedLabelColor: StyleMateColors.textSecondary,
        labelStyle: textTheme.labelLarge?.copyWith(color: contrast),
        unselectedLabelStyle: textTheme.labelMedium?.copyWith(
          color: StyleMateColors.textSecondary,
        ),
        indicatorColor: contrast,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: line,
        overlayColor: WidgetStatePropertyAll<Color>(
          contrast.withValues(alpha: 0.08),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: complementary,
        surfaceTintColor: complementary,
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return textTheme.labelMedium?.copyWith(
            color: contrast,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected) ? contrast : muted,
            size: 24,
          );
        }),
        indicatorColor: secondary,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: complementary,
        surfaceTintColor: complementary,
        elevation: elevationSheet,
        shadowColor: contrast.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusDialog20),
          side: const BorderSide(color: cardBorder, width: borderWidth),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: complementary,
        surfaceTintColor: complementary,
        elevation: elevationSheet,
        shadowColor: contrast.withValues(alpha: 0.12),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusSheet16),
          ),
          side: BorderSide(color: cardBorder, width: borderWidth),
        ),
        showDragHandle: true,
        dragHandleColor: line,
        clipBehavior: Clip.antiAlias,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: complementary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: contrast),
        actionTextColor: contrast,
        closeIconColor: contrast,
        elevation: elevationSheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXL16),
          side: const BorderSide(color: cardBorder, width: borderWidth),
        ),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.all(16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabled
                : StyleMateColors.actionPrimary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabledText
                : StyleMateColors.onActionPrimary;
          }),
          overlayColor: WidgetStatePropertyAll<Color>(
            complementary.withValues(alpha: 0.12),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(textTheme.labelLarge!),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 56)),
          maximumSize: const WidgetStatePropertyAll<Size>(Size.infinite),
          padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
          elevation: const WidgetStatePropertyAll<double>(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabledText
                : contrast;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? StyleMateColors.disabledBorder
                  : StyleMateColors.actionSecondaryBorder,
              width: 1,
            );
          }),
          textStyle: WidgetStatePropertyAll<TextStyle>(textTheme.labelLarge!),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabledText
                : contrast;
          }),
          textStyle: WidgetStatePropertyAll<TextStyle>(textTheme.labelLarge!),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabled
                : StyleMateColors.actionPrimary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabledText
                : StyleMateColors.onActionPrimary;
          }),
          textStyle: WidgetStatePropertyAll<TextStyle>(textTheme.labelLarge!),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 56)),
          padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          elevation: const WidgetStatePropertyAll<double>(0),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? StyleMateColors.disabledText
                : contrast;
          }),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          fixedSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
          padding: const WidgetStatePropertyAll<EdgeInsets>(EdgeInsets.all(8)),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return contrast;
          if (states.contains(WidgetState.disabled)) {
            return StyleMateColors.disabledText;
          }
          return complementary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return secondary;
          if (states.contains(WidgetState.disabled)) {
            return StyleMateColors.disabled;
          }
          return StyleMateColors.surfaceSubtle;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.disabled)
              ? StyleMateColors.disabledBorder
              : contrast;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return contrast;
          if (states.contains(WidgetState.disabled)) {
            return StyleMateColors.disabled;
          }
          return complementary;
        }),
        checkColor: const WidgetStatePropertyAll<Color>(complementary),
        side: const BorderSide(color: contrast, width: borderWidth),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.disabled)
              ? StyleMateColors.disabledText
              : contrast;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: contrast,
        inactiveTrackColor: line,
        thumbColor: contrast,
        overlayColor: contrast.withValues(alpha: 0.12),
        valueIndicatorColor: contrast,
        valueIndicatorTextStyle: textTheme.bodySmall?.copyWith(
          color: complementary,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: contrast,
        textColor: contrast,
        minTileHeight: 48,
        selectedColor: contrast,
        selectedTileColor: secondary,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: complementary,
        surfaceTintColor: complementary,
        textStyle: textTheme.bodyMedium?.copyWith(color: contrast),
        iconColor: contrast,
      ),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(
          color: contrast,
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        textStyle: TextStyle(color: complementary, fontSize: 12),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        waitDuration: Duration(milliseconds: 500),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: contrast,
        linearTrackColor: secondary,
        circularTrackColor: secondary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll<Color>(
          contrast.withValues(alpha: 0.45),
        ),
        trackColor: WidgetStatePropertyAll<Color>(secondary),
        radius: const Radius.circular(999),
        thickness: const WidgetStatePropertyAll<double>(4),
      ),
    );
  }

  static TextTheme _textTheme() {
    TextStyle body(double size, double height, FontWeight weight) => TextStyle(
      fontFamily: kFontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      fontWeight: weight,
      height: height / size,
      color: contrast,
    );

    // TASK-106: una sola familia tipográfica en toda la app. Los títulos ya no
    // usan `serif`; conservan su escala y peso editorial con la familia base.
    TextStyle display(double size, double height) => TextStyle(
      fontFamily: kFontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: height / size,
      color: contrast,
    );

    return TextTheme(
      displayLarge: display(40, 46),
      displayMedium: display(34, 40),
      displaySmall: display(28, 34),
      headlineLarge: display(32, 40),
      headlineMedium: display(28, 34),
      headlineSmall: display(24, 30),
      titleLarge: body(20, 26, FontWeight.w600),
      titleMedium: body(16, 24, FontWeight.w600),
      titleSmall: body(14, 20, FontWeight.w600),
      bodyLarge: body(16, 24, FontWeight.w400),
      bodyMedium: body(14, 20, FontWeight.w400),
      bodySmall: body(14, 20, FontWeight.w400),
      labelLarge: body(16, 22, FontWeight.w600),
      labelMedium: body(14, 20, FontWeight.w500),
      labelSmall: body(12, 18, FontWeight.w500),
    );
  }
}

class _StyleMateNoTransitionPageTransitionsBuilder
    extends PageTransitionsBuilder {
  const _StyleMateNoTransitionPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
