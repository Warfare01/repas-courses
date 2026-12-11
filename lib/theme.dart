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

const Color _seed = Color(0xFF4F7A4A);

ThemeData buildAppTheme(Brightness brightness) {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: brightness,
  );
  final bool dark = brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF141816) : scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF1E2421) : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: dark ? 0.35 : 0.6),
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF141816) : scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF232A26) : scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.5),
    ),
  );
}
