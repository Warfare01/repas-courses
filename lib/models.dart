import 'dart:math';

/// Rayons du magasin, dans l'ordre par défaut.
enum Aisle {
  fruitsLegumes,
  boucherie,
  poisson,
  cremerie,
  pain,
  epicerie,
  surgeles,
  boissons,
  hygiene,
  autre,
}

extension AisleInfo on Aisle {
  String get label {
    switch (this) {
      case Aisle.fruitsLegumes:
        return 'Fruits et légumes';
      case Aisle.boucherie:
        return 'Boucherie';
      case Aisle.poisson:
        return 'Poisson';
      case Aisle.cremerie:
        return 'Crémerie';
      case Aisle.pain:
        return 'Pain';
      case Aisle.epicerie:
        return 'Épicerie';
      case Aisle.surgeles:
        return 'Surgelés';
      case Aisle.boissons:
        return 'Boissons';
      case Aisle.hygiene:
        return 'Hygiène';
      case Aisle.autre:
        return 'Autre';
    }
  }

  static Aisle parse(String? value) {
    return Aisle.values.firstWhere(
      (Aisle a) => a.name == value,
      orElse: () => Aisle.autre,
    );
  }
}

/// Catégories de plats.
enum DishCategory { entree, plat, dessert, petitDejeuner, autre }

extension DishCategoryInfo on DishCategory {
  String get label {
    switch (this) {
      case DishCategory.entree:
        return 'Entrée';
      case DishCategory.plat:
        return 'Plat';
      case DishCategory.dessert:
        return 'Dessert';
      case DishCategory.petitDejeuner:
        return 'Petit-déjeuner';
      case DishCategory.autre:
        return 'Autre';
    }
  }

  static DishCategory parse(String? value) {
    return DishCategory.values.firstWhere(
      (DishCategory c) => c.name == value,
      orElse: () => DishCategory.autre,
    );
  }
}

/// Repas de la journée.
enum MealType { matin, midi, soir }

extension MealTypeInfo on MealType {
  String get label {
    switch (this) {
      case MealType.matin:
        return 'Matin';
      case MealType.midi:
        return 'Midi';
      case MealType.soir:
        return 'Soir';
    }
  }
}

/// Unités de quantité.
enum Unit { g, kg, ml, l, piece, cuillere }

extension UnitInfo on Unit {
  String get label {
    switch (this) {
      case Unit.g:
        return 'g';
      case Unit.kg:
        return 'kg';
      case Unit.ml:
        return 'ml';
      case Unit.l:
        return 'l';
      case Unit.piece:
        return 'pièce';
      case Unit.cuillere:
        return 'cuillère';
    }
  }

  String get pluralLabel => this == Unit.piece ? 'pièces' : 'cuillères';

  /// Famille d'unités : les unités d'une même famille s'additionnent.
  UnitFamily get family {
    switch (this) {
      case Unit.g:
      case Unit.kg:
        return UnitFamily.masse;
      case Unit.ml:
      case Unit.l:
        return UnitFamily.volume;
      case Unit.piece:
        return UnitFamily.piece;
      case Unit.cuillere:
        return UnitFamily.cuillere;
    }
  }

  /// Quantité convertie dans l'unité de base de la famille (g ou ml).
  double toBase(double quantity) {
    switch (this) {
      case Unit.kg:
        return quantity * 1000;
      case Unit.l:
        return quantity * 1000;
      default:
        return quantity;
    }
  }

  static Unit parse(String? value) {
    return Unit.values.firstWhere(
      (Unit u) => u.name == value,
      orElse: () => Unit.piece,
    );
  }
}

enum UnitFamily { masse, volume, piece, cuillere }

extension UnitFamilyInfo on UnitFamily {
  Unit get baseUnit {
    switch (this) {
      case UnitFamily.masse:
        return Unit.g;
      case UnitFamily.volume:
        return Unit.ml;
      case UnitFamily.piece:
        return Unit.piece;
      case UnitFamily.cuillere:
        return Unit.cuillere;
    }
  }
}

/// Formate une quantité en français : 1,5 et non 1.5 ; 1 kg et non 1000 g.
String formatQuantity(double quantity, Unit unit) {
  Unit displayUnit = unit;
  double value = quantity;

  if (unit.family == UnitFamily.masse && unit.toBase(quantity) >= 1000) {
    displayUnit = Unit.kg;
    value = unit.toBase(quantity) / 1000;
  } else if (unit.family == UnitFamily.volume && unit.toBase(quantity) >= 1000) {
    displayUnit = Unit.l;
    value = unit.toBase(quantity) / 1000;
  } else if (unit == Unit.kg && quantity < 1) {
    displayUnit = Unit.g;
    value = quantity * 1000;
  } else if (unit == Unit.l && quantity < 1) {
    displayUnit = Unit.ml;
    value = quantity * 1000;
  }

  String text;
  double rounded = (value * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) {
    text = rounded.toInt().toString();
  } else {
    text = rounded
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
    text = text.replaceAll('.', ',');
  }

  if (displayUnit == Unit.piece || displayUnit == Unit.cuillere) {
    double count = rounded.abs();
    String label = count > 1 ? displayUnit.pluralLabel : displayUnit.label;
    return '$text $label';
  }
  return '$text ${displayUnit.label}';
}

/// Un ingrédient d'un plat.
class Ingredient {
  Ingredient({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.aisle,
  });

  String name;
  double quantity;
  Unit unit;
  Aisle aisle;

  Ingredient copy() {
    return Ingredient(
      name: name,
      quantity: quantity,
      unit: unit,
      aisle: aisle,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'quantity': quantity,
      'unit': unit.name,
      'aisle': aisle.name,
    };
  }

  factory Ingredient.fromJson(Map<String, dynamic> json) {
    return Ingredient(
      name: (json['name'] as String?) ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      unit: UnitInfo.parse(json['unit'] as String?),
      aisle: AisleInfo.parse(json['aisle'] as String?),
    );
  }
}

/// Un plat enregistré.
class Dish {
  Dish({
    required this.id,
    required this.name,
    required this.category,
    required this.ingredients,
    required this.servings,
  });

  String id;
  String name;
  DishCategory category;
  List<Ingredient> ingredients;
  int servings;

  Dish copy() {
    return Dish(
      id: id,
      name: name,
      category: category,
      ingredients: ingredients.map((Ingredient i) => i.copy()).toList(),
      servings: servings,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'category': category.name,
      'servings': servings,
      'ingredients':
          ingredients.map((Ingredient i) => i.toJson()).toList(growable: false),
    };
  }

  factory Dish.fromJson(Map<String, dynamic> json) {
    return Dish(
      id: (json['id'] as String?) ?? newId(),
      name: (json['name'] as String?) ?? 'Sans nom',
      category: DishCategoryInfo.parse(json['category'] as String?),
      servings: (json['servings'] as num?)?.toInt() ?? 4,
      ingredients: ((json['ingredients'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(Ingredient.fromJson)
          .toList(),
    );
  }
}

/// Un article ajouté à la main dans la liste de courses.
class ExtraItem {
  ExtraItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.aisle,
    this.checked = false,
  });

  String id;
  String name;
  double quantity;
  Unit unit;
  Aisle aisle;
  bool checked;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'quantity': quantity,
      'unit': unit.name,
      'aisle': aisle.name,
      'checked': checked,
    };
  }

  factory ExtraItem.fromJson(Map<String, dynamic> json) {
    return ExtraItem(
      id: (json['id'] as String?) ?? newId(),
      name: (json['name'] as String?) ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      unit: UnitInfo.parse(json['unit'] as String?),
      aisle: AisleInfo.parse(json['aisle'] as String?),
      checked: (json['checked'] as bool?) ?? false,
    );
  }
}

/// Réglages de l'application.
class AppSettings {
  AppSettings({
    this.servings = 4,
    List<Aisle>? aisleOrder,
    this.reminderEnabled = false,
    this.reminderDay = 6,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.darkMode = true,
  }) : aisleOrder = aisleOrder ?? List<Aisle>.of(Aisle.values);

  int servings;
  List<Aisle> aisleOrder;
  bool reminderEnabled;

  /// 1 = lundi … 7 = dimanche (comme DateTime.weekday).
  int reminderDay;
  int reminderHour;
  int reminderMinute;
  bool darkMode;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'servings': servings,
      'aisleOrder': aisleOrder.map((Aisle a) => a.name).toList(growable: false),
      'reminderEnabled': reminderEnabled,
      'reminderDay': reminderDay,
      'reminderHour': reminderHour,
      'reminderMinute': reminderMinute,
      'darkMode': darkMode,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    List<Aisle> order = ((json['aisleOrder'] as List<dynamic>?) ?? <dynamic>[])
        .map((dynamic e) => AisleInfo.parse(e as String?))
        .toList();
    for (Aisle aisle in Aisle.values) {
      if (!order.contains(aisle)) {
        order.add(aisle);
      }
    }
    return AppSettings(
      servings: ((json['servings'] as num?)?.toInt() ?? 4).clamp(1, 10),
      aisleOrder: order,
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
      reminderDay: ((json['reminderDay'] as num?)?.toInt() ?? 6).clamp(1, 7),
      reminderHour: ((json['reminderHour'] as num?)?.toInt() ?? 9).clamp(0, 23),
      reminderMinute:
          ((json['reminderMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      darkMode: (json['darkMode'] as bool?) ?? true,
    );
  }
}

/// Toutes les données de l'application.
class AppData {
  AppData({
    List<Dish>? dishes,
    Map<String, Map<int, String>>? plan,
    Map<String, List<ExtraItem>>? extras,
    Map<String, List<String>>? checked,
    Map<String, List<String>>? removed,
    AppSettings? settings,
  })  : dishes = dishes ?? <Dish>[],
        plan = plan ?? <String, Map<int, String>>{},
        extras = extras ?? <String, List<ExtraItem>>{},
        checked = checked ?? <String, List<String>>{},
        removed = removed ?? <String, List<String>>{},
        settings = settings ?? AppSettings();

  List<Dish> dishes;

  /// Clé : lundi de la semaine (aaaa-mm-jj). Valeur : index de repas -> id de plat.
  Map<String, Map<int, String>> plan;
  Map<String, List<ExtraItem>> extras;

  /// Clé : lundi de la semaine. Valeur : clés d'articles achetés.
  Map<String, List<String>> checked;

  /// Clé : lundi de la semaine. Valeur : clés d'articles retirés de la liste.
  Map<String, List<String>> removed;
  AppSettings settings;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 1,
      'dishes': dishes.map((Dish d) => d.toJson()).toList(growable: false),
      'plan': plan.map((String week, Map<int, String> slots) =>
          MapEntry<String, dynamic>(
              week,
              slots.map((int slot, String dishId) =>
                  MapEntry<String, String>(slot.toString(), dishId)))),
      'extras': extras.map((String week, List<ExtraItem> items) =>
          MapEntry<String, dynamic>(
              week, items.map((ExtraItem e) => e.toJson()).toList())),
      'checked': checked,
      'removed': removed,
      'settings': settings.toJson(),
    };
  }

  factory AppData.fromJson(Map<String, dynamic> json) {
    Map<String, Map<int, String>> plan = <String, Map<int, String>>{};
    ((json['plan'] as Map<String, dynamic>?) ?? <String, dynamic>{})
        .forEach((String week, dynamic value) {
      if (value is Map<String, dynamic>) {
        Map<int, String> slots = <int, String>{};
        value.forEach((String key, dynamic dishId) {
          int? slot = int.tryParse(key);
          if (slot != null && dishId is String) {
            slots[slot] = dishId;
          }
        });
        if (slots.isNotEmpty) {
          plan[week] = slots;
        }
      }
    });

    Map<String, List<ExtraItem>> extras = <String, List<ExtraItem>>{};
    ((json['extras'] as Map<String, dynamic>?) ?? <String, dynamic>{})
        .forEach((String week, dynamic value) {
      if (value is List<dynamic>) {
        List<ExtraItem> items = value
            .whereType<Map<String, dynamic>>()
            .map(ExtraItem.fromJson)
            .toList();
        if (items.isNotEmpty) {
          extras[week] = items;
        }
      }
    });

    Map<String, List<String>> checked = <String, List<String>>{};
    ((json['checked'] as Map<String, dynamic>?) ?? <String, dynamic>{})
        .forEach((String week, dynamic value) {
      if (value is List<dynamic>) {
        checked[week] = value.whereType<String>().toList();
      }
    });

    Map<String, List<String>> removed = <String, List<String>>{};
    ((json['removed'] as Map<String, dynamic>?) ?? <String, dynamic>{})
        .forEach((String week, dynamic value) {
      if (value is List<dynamic>) {
        removed[week] = value.whereType<String>().toList();
      }
    });

    return AppData(
      dishes: ((json['dishes'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(Dish.fromJson)
          .toList(),
      plan: plan,
      extras: extras,
      checked: checked,
      removed: removed,
      settings: json['settings'] is Map<String, dynamic>
          ? AppSettings.fromJson(json['settings'] as Map<String, dynamic>)
          : AppSettings(),
    );
  }

  AppData copy() {
    return AppData.fromJson(toJson());
  }
}

/// Date du lundi de la semaine qui contient [date].
DateTime startOfWeek(DateTime date) {
  DateTime day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// Clé de semaine au format aaaa-mm-jj (le lundi).
String weekKey(DateTime weekStart) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${weekStart.year.toString().padLeft(4, '0')}-'
      '${two(weekStart.month)}-${two(weekStart.day)}';
}

String dateKey(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-'
      '${two(date.month)}-${two(date.day)}';
}

int _idCounter = 0;

/// Identifiant unique local, sans aucun service en ligne.
String newId() {
  _idCounter++;
  return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter'
      '${Random().nextInt(9999)}';
}

const List<String> frenchWeekdays = <String>[
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

const List<String> frenchMonths = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String formatDate(DateTime date) {
  return '${date.day} ${frenchMonths[date.month - 1]} ${date.year}';
}

String formatWeekRange(DateTime weekStart) {
  DateTime end = weekStart.add(const Duration(days: 6));
  if (weekStart.month == end.month) {
    return 'du ${weekStart.day} au ${end.day} ${frenchMonths[end.month - 1]}';
  }
  return 'du ${weekStart.day} ${frenchMonths[weekStart.month - 1]} '
      'au ${end.day} ${frenchMonths[end.month - 1]}';
}
