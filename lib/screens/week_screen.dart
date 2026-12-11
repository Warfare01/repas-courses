import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models.dart';
import '../shopping.dart';
import '../store.dart';

class WeekScreen extends StatelessWidget {
  const WeekScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _clearWeek(BuildContext context) async {
    final bool ok = await confirm(
      context,
      title: 'Vider la semaine ?',
      message: 'Les 7 jours seront vidés. Cette action ne peut pas être annulée.',
      confirmLabel: 'Vider',
    );
    if (ok) {
      store.clearWeek(store.weekStart);
      if (context.mounted) {
        showMessage(context, 'Semaine vidée.');
      }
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
        const double spacing = 12;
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
  });

  final AppStore store;
  final WeekSummary summary;
  final VoidCallback onClear;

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
                Icon(Icons.calendar_month, color: scheme.primary, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Semaine ${formatWeekRange(store.weekStart)}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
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
            const SizedBox(height: 14),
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
          : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openPicker(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: filled
                  ? Colors.transparent
                  : scheme.outlineVariant.withValues(alpha: 0.7),
              style: filled ? BorderStyle.none : BorderStyle.solid,
            ),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 44,
                child: Text(
                  meal.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
      showDragHandle: true,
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
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final List<Dish> dishes = widget.store.data.dishes
        .where((Dish d) =>
            _query.isEmpty ||
            d.name.toLowerCase().contains(_query.toLowerCase()))
        .toList()
      ..sort((Dish a, Dish b) => a.name.toLowerCase().compareTo(
            b.name.toLowerCase(),
          ));

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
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
                autofocus: false,
                decoration: const InputDecoration(
                  hintText: 'Rechercher un plat',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (String value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: dishes.isEmpty
                  ? const Center(child: Text('Aucun plat trouvé.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                      itemCount: dishes.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 12, endIndent: 12),
                      itemBuilder: (BuildContext context, int index) {
                        final Dish dish = dishes[index];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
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
                          trailing: dish.id == widget.selected?.id
                              ? const Icon(Icons.check)
                              : null,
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
