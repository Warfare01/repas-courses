import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Couleur et icône de chaque rayon.
class AisleStyle {
  const AisleStyle(this.color, this.icon);

  final Color color;
  final IconData icon;
}

AisleStyle aisleStyle(Aisle aisle) {
  switch (aisle) {
    case Aisle.fruitsLegumes:
      return const AisleStyle(Color(0xFF3E8E41), Icons.eco);
    case Aisle.boucherie:
      return const AisleStyle(Color(0xFFC0392B), Icons.kebab_dining);
    case Aisle.poisson:
      return const AisleStyle(Color(0xFF1B6CA8), Icons.phishing);
    case Aisle.cremerie:
      return const AisleStyle(Color(0xFFD68910), Icons.egg_alt);
    case Aisle.pain:
      return const AisleStyle(Color(0xFF8D6E63), Icons.bakery_dining);
    case Aisle.epicerie:
      return const AisleStyle(Color(0xFF7D3C98), Icons.shopping_basket);
    case Aisle.surgeles:
      return const AisleStyle(Color(0xFF0288D1), Icons.ac_unit);
    case Aisle.boissons:
      return const AisleStyle(Color(0xFF00897B), Icons.local_drink);
    case Aisle.hygiene:
      return const AisleStyle(Color(0xFF5C6BC0), Icons.soap);
    case Aisle.autre:
      return const AisleStyle(Color(0xFF757575), Icons.category);
  }
}

/// Couleur et icône de chaque catégorie de plat.
AisleStyle categoryStyle(DishCategory category) {
  switch (category) {
    case DishCategory.petitDejeuner:
      return const AisleStyle(Color(0xFFD68910), Icons.free_breakfast);
    case DishCategory.entree:
      return const AisleStyle(Color(0xFF3E8E41), Icons.local_dining);
    case DishCategory.plat:
      return const AisleStyle(Color(0xFFC0563B), Icons.restaurant);
    case DishCategory.dessert:
      return const AisleStyle(Color(0xFFB0447A), Icons.cake);
    case DishCategory.autre:
      return const AisleStyle(Color(0xFF607D8B), Icons.restaurant_menu);
  }
}

/// Icône de chaque moment de la journée.
IconData mealIcon(MealType meal) {
  switch (meal) {
    case MealType.matin:
      return Icons.free_breakfast_outlined;
    case MealType.midi:
      return Icons.lunch_dining_outlined;
    case MealType.soir:
      return Icons.dinner_dining_outlined;
  }
}

const Color _seed = Color(0xFF4F7A4A);

ThemeData buildAppTheme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final ColorScheme base = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: brightness,
  );
  final ColorScheme scheme = dark
      ? base.copyWith(
          surface: const Color(0xFF121613),
          surfaceContainerLowest: const Color(0xFF1A201C),
          surfaceContainerLow: const Color(0xFF1E2520),
          surfaceContainer: const Color(0xFF222A24),
          surfaceContainerHigh: const Color(0xFF28312A),
          surfaceContainerHighest: const Color(0xFF2E3830),
        )
      : base.copyWith(
          surface: const Color(0xFFF3F6F1),
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFF8FAF6),
          surfaceContainer: const Color(0xFFEDF2EA),
          surfaceContainerHigh: const Color(0xFFE6EDE3),
          surfaceContainerHighest: const Color(0xFFDFE8DC),
        );

  final Color cardColor =
      dark ? const Color(0xFF1B211D) : const Color(0xFFFFFFFF);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.4 : 0.7),
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
        letterSpacing: -0.2,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark
          ? const Color(0xFF222A24)
          : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.3 : 0.5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: scheme.outlineVariant, width: 1.2),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      selectedColor: scheme.primaryContainer,
      side: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: dark ? 0.35 : 0.6),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: scheme.onPrimaryContainer,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      showCheckmark: false,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: scheme.outline, width: 1.8),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
        return s.contains(WidgetState.selected)
            ? Colors.transparent
            : scheme.outlineVariant;
      }),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      elevation: 0,
      backgroundColor: dark ? const Color(0xFF181E1A) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
        return TextStyle(
          fontFamily: 'Roboto',
          fontSize: 12.5,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.all(14),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardColor,
      modalBackgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outlineVariant,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: cardColor,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 14,
        color: scheme.onSurface,
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      iconColor: scheme.onSurfaceVariant,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: scheme.surfaceContainerHighest,
      linearMinHeight: 8,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.5),
      space: 1,
      thickness: 1,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12),
    ),
  );
}
