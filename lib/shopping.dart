import 'models.dart';

/// Une ligne de la liste de courses.
class ShoppingLine {
  ShoppingLine({
    required this.key,
    required this.name,
    required this.quantity,
    required this.family,
    required this.aisle,
    this.checked = false,
    this.extraId,
  });

  final String key;
  final String name;

  /// Quantité dans l'unité de base de la famille (g, ml, pièce, cuillère).
  final double quantity;
  final UnitFamily family;
  final Aisle aisle;
  final bool checked;
  final String? extraId;

  bool get isExtra => extraId != null;

  String get quantityLabel => formatQuantity(quantity, family.baseUnit);
}

/// Les lignes d'un même rayon.
class ShoppingGroup {
  ShoppingGroup(this.aisle, this.lines);

  final Aisle aisle;
  final List<ShoppingLine> lines;

  int get boughtCount => lines.where((ShoppingLine l) => l.checked).length;
}

/// Compte les repas prévus et vides d'une semaine.
class WeekSummary {
  WeekSummary({required this.planned, required this.empty});

  final int planned;
  final int empty;
}

String normalizeIngredient(String name) {
  return name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

/// Clé stable d'une ligne, utilisée pour les cases cochées.
String lineKey(String name, UnitFamily family) {
  return 'meal:${normalizeIngredient(name)}:${family.name}';
}

class _Accumulator {
  _Accumulator(this.name, this.family, this.aisle, this.quantity);

  final String name;
  final UnitFamily family;
  Aisle aisle;
  double quantity;
}

/// Construit la liste de courses de la semaine, groupée par rayon,
/// dans l'ordre choisi dans les réglages.
List<ShoppingGroup> buildShoppingGroups(AppData data, DateTime weekStart) {
  final String week = weekKey(weekStart);
  final Set<String> removed =
      (data.removed[week] ?? <String>[]).toSet();
  final Set<String> checked = (data.checked[week] ?? <String>[]).toSet();
  final Map<String, Dish> dishes = <String, Dish>{
    for (Dish dish in data.dishes) dish.id: dish,
  };
  final int servings = data.settings.servings;
  final Map<String, _Accumulator> totals = <String, _Accumulator>{};
  final Map<int, String> slots = data.plan[week] ?? <int, String>{};

  for (int slot = 0; slot < 21; slot++) {
    final String? dishId = slots[slot];
    if (dishId == null) {
      continue;
    }
    final Dish? dish = dishes[dishId];
    if (dish == null) {
      continue;
    }
    final double factor = servings / (dish.servings <= 0 ? 1 : dish.servings);
    for (Ingredient ingredient in dish.ingredients) {
      final String key = lineKey(ingredient.name, ingredient.unit.family);
      if (removed.contains(key)) {
        continue;
      }
      final double quantity = ingredient.unit.toBase(ingredient.quantity) * factor;
      final _Accumulator? existing = totals[key];
      if (existing == null) {
        totals[key] = _Accumulator(
          ingredient.name.trim(),
          ingredient.unit.family,
          ingredient.aisle,
          quantity,
        );
      } else {
        existing.quantity += quantity;
      }
    }
  }

  final Map<String, ExtraItem> extraById = <String, ExtraItem>{
    for (ExtraItem item in data.extras[week] ?? <ExtraItem>[]) item.id: item,
  };
  for (ExtraItem item in extraById.values) {
    final String key = 'extra:${item.id}';
    totals[key] = _Accumulator(
      item.name.trim(),
      item.unit.family,
      item.aisle,
      item.unit.toBase(item.quantity),
    );
  }

  final List<ShoppingGroup> groups = <ShoppingGroup>[];
  final Map<Aisle, List<ShoppingLine>> byAisle =
      <Aisle, List<ShoppingLine>>{};

  totals.forEach((String key, _Accumulator acc) {
    if (acc.quantity <= 0) {
      return;
    }
    final bool isExtra = key.startsWith('extra:');
    String? extraId;
    bool isChecked = false;
    if (isExtra) {
      extraId = key.substring(6);
      isChecked = extraById[extraId]?.checked ?? false;
    } else {
      isChecked = checked.contains(key);
    }
    byAisle.putIfAbsent(acc.aisle, () => <ShoppingLine>[]).add(
          ShoppingLine(
            key: key,
            name: acc.name,
            quantity: acc.quantity,
            family: acc.family,
            aisle: acc.aisle,
            checked: isChecked,
            extraId: extraId,
          ),
        );
  });

  final List<Aisle> order = List<Aisle>.of(data.settings.aisleOrder);
  for (Aisle aisle in Aisle.values) {
    if (!order.contains(aisle)) {
      order.add(aisle);
    }
  }

  for (Aisle aisle in order) {
    final List<ShoppingLine> lines = byAisle[aisle] ?? <ShoppingLine>[];
    if (lines.isEmpty) {
      continue;
    }
    lines.sort((ShoppingLine a, ShoppingLine b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    groups.add(ShoppingGroup(aisle, lines));
  }
  return groups;
}

/// Toutes les lignes, sans groupement.
List<ShoppingLine> allShoppingLines(AppData data, DateTime weekStart) {
  final List<ShoppingLine> lines = <ShoppingLine>[];
  for (ShoppingGroup group in buildShoppingGroups(data, weekStart)) {
    lines.addAll(group.lines);
  }
  return lines;
}

WeekSummary weekSummary(AppData data, DateTime weekStart) {
  final Map<int, String> slots = data.plan[weekKey(weekStart)] ?? <int, String>{};
  final Set<String> ids = data.dishes.map((Dish d) => d.id).toSet();
  int planned = 0;
  for (int slot = 0; slot < 21; slot++) {
    final String? id = slots[slot];
    if (id != null && ids.contains(id)) {
      planned++;
    }
  }
  return WeekSummary(planned: planned, empty: 21 - planned);
}

int plannedMeals(AppData data) {
  final Set<String> ids = data.dishes.map((Dish d) => d.id).toSet();
  int total = 0;
  data.plan.forEach((String week, Map<int, String> slots) {
    slots.forEach((int slot, String id) {
      if (ids.contains(id)) {
        total++;
      }
    });
  });
  return total;
}

/// Texte lisible de la liste de courses, avec les cases.
String shoppingListAsText(
  AppData data,
  DateTime weekStart, {
  bool withTitle = true,
}) {
  final StringBuffer buffer = StringBuffer();
  if (withTitle) {
    buffer.writeln('Liste de courses – semaine ${formatWeekRange(weekStart)}');
  }
  final List<ShoppingGroup> groups = buildShoppingGroups(data, weekStart);
  if (groups.isEmpty) {
    buffer.writeln('Liste vide.');
  }
  for (ShoppingGroup group in groups) {
    buffer.writeln();
    buffer.writeln(group.aisle.label);
    for (ShoppingLine line in group.lines) {
      buffer.writeln(
        '${line.checked ? '[x]' : '[ ]'} ${line.name} : ${line.quantityLabel}',
      );
    }
  }
  return buffer.toString().trimRight();
}

/// Texte du plan de la semaine, jour par jour.
String weekPlanAsText(AppData data, DateTime weekStart) {
  final StringBuffer buffer = StringBuffer();
  buffer.writeln('Plan des repas – semaine ${formatWeekRange(weekStart)}');
  final Map<int, String> slots = data.plan[weekKey(weekStart)] ?? <int, String>{};
  final Map<String, Dish> dishes = <String, Dish>{
    for (Dish dish in data.dishes) dish.id: dish,
  };
  for (int day = 0; day < 7; day++) {
    final DateTime date = weekStart.add(Duration(days: day));
    buffer.writeln();
    buffer.writeln('${frenchWeekdays[day]} ${date.day} ${frenchMonths[date.month - 1]}');
    for (int meal = 0; meal < 3; meal++) {
      final String? id = slots[day * 3 + meal];
      final Dish? dish = id == null ? null : dishes[id];
      buffer.writeln(
        '  ${MealType.values[meal].label} : ${dish?.name ?? 'à choisir'}',
      );
    }
  }
  return buffer.toString().trimRight();
}
