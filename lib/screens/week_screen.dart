import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models.dart';
import '../shopping.dart';
import '../store.dart';
import '../theme.dart';

enum _WeekAction { fill, copyPrevious }

class WeekScreen extends StatelessWidget {
  const WeekScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _clearWeek(BuildContext context) async {
    final bool ok = await confirm(
      context,
      title: 'Vider la semaine ?',
      message: 'Les 7 jours seront vidés. Cette action ne peut pas être annulée.',
      confirmLabel: 'Vider',
      destructive: true,
    );
    if (ok) {
      store.clearWeek(store.weekStart);
      if (context.mounted) {
        showMessage(context, 'Semaine vidée.');
      }
    }
  }

  Future<void> _fillEmpty(BuildContext context) async {
    final int filled = store.fillEmptyMeals(store.weekStart);
    if (!context.mounted) {
      return;
    }
    if (filled == 0) {
      showMessage(context, 'Aucun repas vide à remplir.');
    } else if (filled == 1) {
      showMessage(context, '1 repas ajouté au hasard.');
    } else {
      showMessage(context, '$filled repas ajoutés au hasard.');
    }
  }

  Future<void> _copyPrevious(BuildContext context) async {
    final DateTime previous = store.weekStart.subtract(const Duration(days: 7));
    if (weekSummary(store.data, previous).planned == 0) {
      showMessage(context, 'La semaine précédente ne contient aucun repas.');
      return;
    }
    if (weekSummary(store.data, store.weekStart).planned > 0) {
      final bool ok = await confirm(
        context,
        title: 'Copier la semaine précédente ?',
        message: 'Les repas déjà prévus cette semaine seront remplacés par '
            'ceux de la semaine précédente.',
        confirmLabel: 'Copier',
      );
      if (!ok || !context.mounted) {
        return;
      }
    }
    final int count = store.copyWeekFromPrevious(store.weekStart);
    if (context.mounted) {
      showMessage(
        context,
        count == 1
            ? '1 repas copié de la semaine précédente.'
            : '$count repas copiés de la semaine précédente.',
      );
    }
  }

  void _onAction(BuildContext context, _WeekAction action) {
    switch (action) {
      case _WeekAction.fill:
        _fillEmpty(context);
      case _WeekAction.copyPrevious:
        _copyPrevious(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime week = store.weekStart;
    final WeekSummary summary = weekSummary(store.data, week);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 1280
            ? 4
            : constraints.maxWidth >= 980
                ? 3
                : constraints.maxWidth >= 640
                    ? 2
                    : 1;
        const double spacing = 14;
        final double itemWidth =
            (constraints.maxWidth - 32 - spacing * (columns - 1)) / columns;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _WeekHeader(
                store: store,
                summary: summary,
                onClear: () => _clearWeek(context),
                onAction: (_WeekAction action) => _onAction(context, action),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: List<Widget>.generate(7, (int day) {
                  final DateTime date = week.add(Duration(days: day));
                  return SizedBox(
                    width: itemWidth,
                    child: _DayCard(
                      store: store,
                      date: date,
                      dayIndex: day,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.store,
    required this.summary,
    required this.onClear,
    required this.onAction,
  });

  final AppStore store;
  final WeekSummary summary;
  final VoidCallback onClear;
  final ValueChanged<_WeekAction> onAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isCurrent = weekKey(store.weekStart) ==
        weekKey(startOfWeek(DateTime.now()));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        scheme.primary,
                        Color.lerp(scheme.primary, scheme.tertiary, 0.5)!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.calendar_month,
                    color: scheme.onPrimary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Semaine ${formatWeekRange(store.weekStart)}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isCurrent
                            ? 'Cette semaine · ${store.data.settings.servings} portions'
                            : '${store.data.settings.servings} portions',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _CountChip(
                  icon: Icons.check_circle_outline,
                  label: '${summary.planned} repas prévus',
                  color: scheme.primary,
                ),
                _CountChip(
                  icon: Icons.radio_button_unchecked,
                  label: '${summary.empty} repas vides',
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: summary.planned / 21,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                IconButton.filledTonal(
                  onPressed: store.previousWeek,
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Semaine précédente',
                ),
                IconButton.filledTonal(
                  onPressed: store.nextWeek,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Semaine suivante',
                ),
                OutlinedButton.icon(
                  onPressed: store.goToThisWeek,
                  icon: const Icon(Icons.today, size: 18),
                  label: const Text('Cette semaine'),
                ),
                PopupMenuButton<_WeekAction>(
                  tooltip: 'Remplir ou copier',
                  onSelected: onAction,
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<_WeekAction>>[
                    PopupMenuItem<_WeekAction>(
                      value: _WeekAction.fill,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.auto_awesome, size: 20),
                        title: Text('Remplir les repas vides'),
                        subtitle: Text('Des plats variés au hasard'),
                      ),
                    ),
                    PopupMenuItem<_WeekAction>(
                      value: _WeekAction.copyPrevious,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.content_copy, size: 20),
                        title: Text('Copier la semaine précédente'),
                        subtitle: Text('Mêmes repas que la semaine d\'avant'),
                      ),
                    ),
                  ],
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.auto_awesome,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Remplir / copier',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Vider la semaine'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.store,
    required this.date,
    required this.dayIndex,
  });

  final AppStore store;
  final DateTime date;
  final int dayIndex;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isToday = dateKey(date) == dateKey(DateTime.now());
    final Map<int, String> slots = store.slotsOf(store.weekStart);

    return Card(
      shape: isToday
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: scheme.primary, width: 1.6),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    frenchWeekdays[dayIndex],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isToday ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                ),
                if (isToday)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Aujourd\'hui',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                Text(
                  '${date.day} ${frenchMonths[date.month - 1]}',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (int meal = 0; meal < 3; meal++)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _MealTile(
                  store: store,
                  slot: dayIndex * 3 + meal,
                  meal: MealType.values[meal],
                  dish: store.dishById(slots[dayIndex * 3 + meal]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  const _MealTile({
    required this.store,
    required this.slot,
    required this.meal,
    required this.dish,
  });

  final AppStore store;
  final int slot;
  final MealType meal;
  final Dish? dish;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool filled = dish != null;

    return Material(
      color: filled
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.55)
          : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openPicker(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: filled
                  ? Colors.transparent
                  : scheme.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: filled
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  mealIcon(meal),
                  size: 17,
                  color: filled ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 9),
              SizedBox(
                width: 40,
                child: Text(
                  meal.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  dish?.name ?? 'Choisir un plat',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontStyle: filled ? FontStyle.normal : FontStyle.italic,
                    fontWeight: filled ? FontWeight.w600 : FontWeight.w400,
                    color: filled ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                filled ? Icons.edit_outlined : Icons.add,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _DishPickerSheet(
        store: store,
        slot: slot,
        meal: meal,
        selected: dish,
      ),
    );
  }
}

class _DishPickerSheet extends StatefulWidget {
  const _DishPickerSheet({
    required this.store,
    required this.slot,
    required this.meal,
    required this.selected,
  });

  final AppStore store;
  final int slot;
  final MealType meal;
  final Dish? selected;

  @override
  State<_DishPickerSheet> createState() => _DishPickerSheetState();
}

class _DishPickerSheetState extends State<_DishPickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  DishCategory? _category;
  bool _favoritesOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String query = _query.trim().toLowerCase();
    final List<Dish> dishes = widget.store.data.dishes
        .where((Dish d) =>
            (_category == null || d.category == _category) &&
            (!_favoritesOnly || d.favorite) &&
            (query.isEmpty || d.name.toLowerCase().contains(query)))
        .toList()
      ..sort((Dish a, Dish b) {
        if (a.favorite != b.favorite) {
          return a.favorite ? -1 : 1;
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Choisir un plat · ${widget.meal.label}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.selected != null)
                    TextButton.icon(
                      onPressed: () {
                        widget.store.setMeal(
                            widget.store.weekStart, widget.slot, null);
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Retirer'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: 'Rechercher un plat',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (String value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('Tous'),
                      selected: _category == null && !_favoritesOnly,
                      onSelected: (_) => setState(() {
                        _category = null;
                        _favoritesOnly = false;
                      }),
                    ),
                  ),
                  for (DishCategory category in DishCategory.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(category.shortLabel),
                        selected: _category == category,
                        onSelected: (_) => setState(() {
                          _category = _category == category ? null : category;
                        }),
                      ),
                    ),
                  FilterChip(
                    avatar: Icon(
                      _favoritesOnly ? Icons.star : Icons.star_border,
                      size: 16,
                      color: _favoritesOnly ? scheme.onPrimaryContainer : null,
                    ),
                    label: const Text('Favoris'),
                    selected: _favoritesOnly,
                    onSelected: (bool value) =>
                        setState(() => _favoritesOnly = value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: dishes.isEmpty
                  ? const Center(child: Text('Aucun plat trouvé.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                      itemCount: dishes.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, indent: 12, endIndent: 12),
                      itemBuilder: (BuildContext context, int index) {
                        final Dish dish = dishes[index];
                        final AisleStyle style = categoryStyle(dish.category);
                        return ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: style.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(style.icon, size: 19, color: style.color),
                          ),
                          title: Text(
                            dish.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${dish.category.label} · ${dish.servings} portions'
                            ' · ${dish.ingredients.length} ingrédients',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                tooltip: dish.favorite
                                    ? 'Retirer des favoris'
                                    : 'Ajouter aux favoris',
                                icon: Icon(
                                  dish.favorite
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: dish.favorite
                                      ? const Color(0xFFE0A100)
                                      : scheme.onSurfaceVariant,
                                ),
                                onPressed: () {
                                  widget.store.toggleFavorite(dish.id);
                                  setState(() {});
                                },
                              ),
                              if (dish.id == widget.selected?.id)
                                Icon(Icons.check, color: scheme.primary),
                            ],
                          ),
                          onTap: () {
                            widget.store.setMeal(
                              widget.store.weekStart,
                              widget.slot,
                              dish.id,
                            );
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
