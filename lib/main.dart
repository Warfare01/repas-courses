import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'screens/dishes_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shopping_screen.dart';
import 'screens/week_screen.dart';
import 'services/reminder_service.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppStore store = AppStore();
  await store.load();
  await ReminderService.init();
  if (store.data.settings.reminderEnabled) {
    await store.refreshReminder();
  }
  runApp(RepasApp(store: store));
}

class RepasApp extends StatelessWidget {
  const RepasApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, Widget? child) {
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
          themeMode:
              store.data.settings.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: HomeShell(store: store),
        );
      },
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
        title: Text(_titles[_index]),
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
        selectedIndex: _index > 2 ? 0 : _index,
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
    return SizedBox(
      width: 248,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.restaurant,
                    color: scheme.onPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Repas et courses',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _SideItem(
            icon: Icons.calendar_month_outlined,
            label: 'Semaine',
            selected: index == 0,
            onTap: () => onSelect(0),
          ),
          _SideItem(
            icon: Icons.restaurant_menu_outlined,
            label: 'Plats',
            selected: index == 1,
            onTap: () => onSelect(1),
          ),
          _SideItem(
            icon: Icons.shopping_cart_outlined,
            label: 'Courses',
            selected: index == 2,
            onTap: () => onSelect(2),
          ),
          const Divider(height: 24, indent: 16, endIndent: 16),
          _SideItem(
            icon: Icons.settings_outlined,
            label: 'Réglages',
            selected: index == 3,
            onTap: () => onSelect(3),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Hors ligne. Aucun compte.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 22,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color:
                      selected ? scheme.onPrimaryContainer : scheme.onSurface,
                ),
              ),
            ],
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
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Demande « Remplacer » ou « Fusionner » avant un import.
Future<ImportMode?> askImportMode(BuildContext context) {
  return showDialog<ImportMode>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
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
