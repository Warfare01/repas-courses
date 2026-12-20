import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'screens/dishes_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shopping_screen.dart';
import 'screens/week_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppStore store = AppStore();
  await store.load();
  // Les notifications (et les fuseaux horaires) ne sont chargées que si un
  // rappel est déjà activé : démarrage plus léger et moins de mémoire.
  if (store.data.settings.reminderEnabled) {
    unawaited(store.refreshReminder());
  }
  runApp(RepasApp(store: store));
}

class RepasApp extends StatefulWidget {
  const RepasApp({super.key, required this.store});

  final AppStore store;

  @override
  State<RepasApp> createState() => _RepasAppState();
}

class _RepasAppState extends State<RepasApp> with WidgetsBindingObserver {
  late bool _darkMode;

  @override
  void initState() {
    super.initState();
    _darkMode = widget.store.data.settings.darkMode;
    widget.store.addListener(_onStoreChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(RepasApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_onStoreChanged);
      widget.store.addListener(_onStoreChanged);
      _darkMode = widget.store.data.settings.darkMode;
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStoreChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ne reconstruit l'application que si le thème change vraiment.
  void _onStoreChanged() {
    final bool dark = widget.store.data.settings.darkMode;
    if (dark != _darkMode && mounted) {
      setState(() => _darkMode = dark);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      widget.store.flush();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Repas et courses',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr'),
      supportedLocales: const <Locale>[Locale('fr')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      home: HomeShell(store: widget.store),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});

  final AppStore store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _lastTab = 0;

  static const List<String> _titles = <String>[
    'Semaine',
    'Plats',
    'Courses',
    'Réglages',
  ];

  static const List<String> _subtitles = <String>[
    'Planifie les repas de la semaine',
    'Tes recettes, à toi de choisir',
    'Tout ce qu\'il faut acheter',
    'Portions, rappels et transferts',
  ];

  void _select(int index) {
    setState(() {
      if (index < 3) {
        _lastTab = index;
      }
      _index = index;
    });
  }

  Widget _page(int index) {
    switch (index) {
      case 0:
        return WeekScreen(store: widget.store);
      case 1:
        return DishesScreen(store: widget.store);
      case 2:
        return ShoppingScreen(store: widget.store);
      default:
        return SettingsScreen(store: widget.store);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= 900;

    // Seul l'écran visible est construit : les autres pages ne consomment
    // aucune mémoire.
    final Widget content = SafeArea(
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (BuildContext context, Widget? child) => _page(_index),
      ),
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            _SideMenu(
              index: _index,
              onSelect: _select,
            ),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: _index == 3
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Retour',
                onPressed: () => _select(_lastTab),
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(_titles[_index]),
            Text(
              _subtitles[_index],
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (_index != 3)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Réglages',
              onPressed: () => _select(3),
            ),
        ],
      ),
      body: content,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index == 3 ? _lastTab : _index,
        onDestinationSelected: _select,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Semaine',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Plats',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Courses',
          ),
        ],
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 252,
      color: dark ? const Color(0xFF171C18) : const Color(0xFFFBFCF9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        scheme.primary,
                        Color.lerp(scheme.primary, const Color(0xFF8DB36A), 0.55)!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.restaurant,
                    color: scheme.onPrimary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Repas et courses',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        'Hors ligne, sans compte',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _SideItem(
            icon: Icons.calendar_month_outlined,
            selectedIcon: Icons.calendar_month,
            label: 'Semaine',
            selected: index == 0,
            onTap: () => onSelect(0),
          ),
          _SideItem(
            icon: Icons.restaurant_menu_outlined,
            selectedIcon: Icons.restaurant_menu,
            label: 'Plats',
            selected: index == 1,
            onTap: () => onSelect(1),
          ),
          _SideItem(
            icon: Icons.shopping_cart_outlined,
            selectedIcon: Icons.shopping_cart,
            label: 'Courses',
            selected: index == 2,
            onTap: () => onSelect(2),
          ),
          const Divider(height: 26, indent: 16, endIndent: 16),
          _SideItem(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: 'Réglages',
            selected: index == 3,
            onTap: () => onSelect(3),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.lock_outline,
                      size: 16, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tes données restent sur cet appareil.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: <Widget>[
                Icon(
                  selected ? selectedIcon : icon,
                  size: 22,
                  color:
                      selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Affiche un message en bas de l'écran.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Boîte de dialogue de confirmation simple.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
  bool destructive = false,
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        icon: Icon(
          destructive ? Icons.warning_amber_rounded : Icons.help_outline,
          color: destructive ? scheme.error : scheme.primary,
        ),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Demande « Remplacer » ou « Fusionner » avant un import.
Future<ImportMode?> askImportMode(BuildContext context) {
  return showDialog<ImportMode>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      icon: const Icon(Icons.file_download_outlined),
      title: const Text('Importer les données'),
      content: const Text(
        'Remplacer tes données actuelles, ou les fusionner avec les données '
        'importées ? Fusionner garde les plats déjà présents et ajoute les '
        'nouveaux.',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(ImportMode.merge),
          child: const Text('Fusionner'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(ImportMode.replace),
          child: const Text('Remplacer'),
        ),
      ],
    ),
  );
}

enum ImportMode { replace, merge }

/// Nom court du jour de la semaine (1 = lundi).
String weekdayLabel(int day) {
  return frenchWeekdays[(day - 1).clamp(0, 6)];
}
