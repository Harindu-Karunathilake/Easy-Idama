import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const brand = Color(0xFF1471D3);
  static const brandDark = Color(0xFF0B4F9C);
  static const verified = Color(0xFF1E9E5A);
  static const warning = Color(0xFFE08A00);
  static const danger = Color(0xFFD93025);
  static const price = Color(0xFF0B7A43);
  static const priceOnDark = Color(0xFF5BD68F);
  static const featured = Color(0xFFE5A100);
  static const sold = Color(0xFF546E7A);
  static const favorite = Color(0xFFE5484D);
  static const neutral = Color(0xFF757575);

  /// Price text, readable on light and dark surfaces.
  static Color priceOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? priceOnDark : price;

  /// Dark scrim behind text or buttons drawn over photos.
  static Color scrim([double alpha = 0.45]) => Colors.black.withValues(alpha: alpha);
}

/// Corner radii. Use these instead of literal numbers so every screen matches.
class AppRadius {
  AppRadius._();

  /// Thumbnails and small tags.
  static const sm = 8.0;

  /// Buttons, inputs, chips.
  static const md = 12.0;

  /// Cards, photos, banners, chat bubbles.
  static const lg = 16.0;

  /// Bottom sheets and large hero images.
  static const xl = 24.0;

  /// Fully rounded pills.
  static const pill = 999.0;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Spacing scale and standard page padding.
class AppSpacing {
  AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Left/right padding of every page, list and section header.
  static const page = 20.0;

  static const pageInsets = EdgeInsets.fromLTRB(page, lg, page, xl);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);

  /// Icon buttons that sit next to inputs or full-width buttons: same height
  /// and corner radius, so they read as one row.
  static ButtonStyle squareIconButton(BuildContext context, {bool outlined = false}) => IconButton.styleFrom(
    minimumSize: const Size(52, 52),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
    side: outlined ? BorderSide(color: Theme.of(context).colorScheme.outlineVariant) : null,
  );
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
      primary: brightness == Brightness.light ? AppColors.brand : null,
    );
    final isLight = brightness == Brightness.light;
    final radius = BorderRadius.circular(AppRadius.md);

    // One weight per text role, so headings match on every screen.
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Poppins').textTheme;
    final textTheme = base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Poppins',
      textTheme: textTheme,
      scaffoldBackgroundColor: isLight ? const Color(0xFFF6F8FB) : scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        // Lines titles up with page content (AppSpacing.page).
        titleSpacing: AppSpacing.page,
        actionsPadding: const EdgeInsets.only(right: AppSpacing.sm),
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: isLight ? const Color(0xFFF6F8FB) : scheme.surface,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: isLight ? Colors.white : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? Colors.white : scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: scheme.outlineVariant),
        // No labelStyle here: a style without a colour replaces Material's
        // default and left chip labels invisible. Poppins comes from fontFamily.
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 2,
        backgroundColor: isLight ? Colors.white : scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl))),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.page)),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    );
  }
}
