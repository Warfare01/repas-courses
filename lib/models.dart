import 'dart:math';

/// Limites de saisie : elles protègent l'affichage et l'import de données
/// abîmées ou trop grosses.
const int maxDishNameLength = 80;
const int maxIngredientNameLength = 60;
const int maxStepLength = 400;
const int maxStepsPerDish = 30;
const int maxIngredientsPerDish = 100;
const int maxDishes = 2000;
const int maxExtrasPerWeek = 300;
const int maxListPerWeek = 2000;
const double maxQuantity = 100000;

final RegExp _controlChars = RegExp(r'[\u0000-\u001F\u007F]');
final RegExp _spaces = RegExp(r'\s+');
const Map<String, dynamic> _emptyMap = <String, dynamic>{};
const List<dynamic> _emptyList = <dynamic>[];

/// Nettoie un texte venant d'un formulaire ou d'un fichier : retire les
/// caractères de contrôle, les espaces inutiles et coupe au-delà de [maxLength].
String cleanText(Object? value, int maxLength) {
  if (value is! String) {
    return '';
  }
  final String cleaned =
      value.replaceAll(_controlChars, ' ').replaceAll(_spaces, ' ').trim();
  if (cleaned.length <= maxLength) {
    return cleaned;
  }
  return cleaned.substring(0, maxLength).trim();
}

/// Lit une valeur JSON sans jamais lever d'erreur de type.
Map<String, dynamic> asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    final Map<String, dynamic> result = <String, dynamic>{};
    value.forEach((Object? key, Object? entry) {
      if (key is String) {
        result[key] = entry;
      }
    });
    return result;
  }
  return _emptyMap;
}

List<dynamic> asJsonList(Object? value) {
  return value is List ? value : _emptyList;
}

int asInt(Object? value, int fallback) {
  if (value is num) {
    return value.isFinite ? value.toInt() : fallback;
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? fallback;
  }
  return fallback;
}

bool asBool(Object? value, bool fallback) {
  return value is bool ? value : fallback;
}

String asString(Object? value) {
  return value is String ? value : '';
}

/// Nettoie une quantité : un nombre fini, positif et pas trop grand.
double cleanQuantity(Object? value, {double fallback = 1}) {
  final double? parsed;
  if (value is num) {
    parsed = value.toDouble();
  } else if (value is String) {
    parsed = double.tryParse(value.trim().replaceAll(',', '.'));
  } else {
    parsed = null;
  }
  if (parsed == null || !parsed.isFinite || parsed <= 0) {
    return fallback;
  }
  return parsed > maxQuantity ? maxQuantity : parsed;
}

final RegExp _weekKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool isValidWeekKey(Object? value) {
  if (value is! String || !_weekKeyPattern.hasMatch(value)) {
    return false;
  }
  final int year = int.parse(value.substring(0, 4));
  final int month = int.parse(value.substring(5, 7));
  final int day = int.parse(value.substring(8, 10));
  final DateTime date = DateTime(year, month, day);
  return date.year == year && date.month == month && date.day == day;
}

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

  static Aisle parse(Object? value) {
    for (Aisle aisle in Aisle.values) {
      if (aisle.name == value) {
        return aisle;
      }
    }
    return Aisle.autre;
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

  /// Forme courte pour les filtres.
  String get shortLabel =>
      this == DishCategory.petitDejeuner ? 'Petit-déj' : label;

  static DishCategory parse(Object? value) {
    for (DishCategory category in DishCategory.values) {
      if (category.name == value) {
        return category;
      }
    }
    return DishCategory.autre;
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

  static Unit parse(Object? value) {
    for (Unit unit in Unit.values) {
      if (unit.name == value) {
        return unit;
      }
    }
    return Unit.piece;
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
  } else if (unit.family == UnitFamily.volume &&
      unit.toBase(quantity) >= 1000) {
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
      name: cleanText(json['name'], maxIngredientNameLength),
      quantity: cleanQuantity(json['quantity']),
      unit: UnitInfo.parse(json['unit']),
      aisle: AisleInfo.parse(json['aisle']),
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
    List<String>? steps,
    this.favorite = false,
  }) : steps = steps ?? <String>[];

  String id;
  String name;
  DishCategory category;
  List<Ingredient> ingredients;
  int servings;

  /// Étapes de préparation, une par ligne.
  List<String> steps;
  bool favorite;

  Dish copy() {
    return Dish(
      id: id,
      name: name,
      category: category,
      ingredients: ingredients.map((Ingredient i) => i.copy()).toList(),
      servings: servings,
      steps: List<String>.of(steps),
      favorite: favorite,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'category': category.name,
      'servings': servings,
      'favorite': favorite,
      'ingredients':
          ingredients.map((Ingredient i) => i.toJson()).toList(growable: false),
      'steps': steps,
    };
  }

  factory Dish.fromJson(Map<String, dynamic> json) {
    final String name = cleanText(json['name'], maxDishNameLength);
    final List<Ingredient> ingredients = <Ingredient>[];
    for (final Object? raw in asJsonList(json['ingredients'])) {
      if (ingredients.length >= maxIngredientsPerDish) {
        break;
      }
      if (raw is! Map) {
        continue;
      }
      final Ingredient ingredient = Ingredient.fromJson(asJsonMap(raw));
      if (ingredient.name.isNotEmpty) {
        ingredients.add(ingredient);
      }
    }
    final List<String> steps = <String>[];
    for (final Object? raw in asJsonList(json['steps'])) {
      if (steps.length >= maxStepsPerDish) {
        break;
      }
      final String step = cleanText(raw, maxStepLength);
      if (step.isNotEmpty) {
        steps.add(step);
      }
    }
    final String rawId = asString(json['id']).trim();
    return Dish(
      id: rawId.isEmpty || rawId.length > 120 ? newId() : rawId,
      name: name.isEmpty ? 'Sans nom' : name,
      category: DishCategoryInfo.parse(json['category']),
      servings: asInt(json['servings'], 4).clamp(1, 50),
      ingredients: ingredients,
      steps: steps,
      favorite: asBool(json['favorite'], false),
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
    final String rawId = asString(json['id']).trim();
    return ExtraItem(
      id: rawId.isEmpty || rawId.length > 120 ? newId() : rawId,
      name: cleanText(json['name'], maxIngredientNameLength),
      quantity: cleanQuantity(json['quantity']),
      unit: UnitInfo.parse(json['unit']),
      aisle: AisleInfo.parse(json['aisle']),
      checked: asBool(json['checked'], false),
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
    final List<Aisle> order = <Aisle>[];
    for (final Object? raw in asJsonList(json['aisleOrder'])) {
      if (raw is! String) {
        continue;
      }
      for (Aisle aisle in Aisle.values) {
        if (aisle.name == raw && !order.contains(aisle)) {
          order.add(aisle);
        }
      }
    }
    for (Aisle aisle in Aisle.values) {
      if (!order.contains(aisle)) {
        order.add(aisle);
      }
    }
    return AppSettings(
      servings: asInt(json['servings'], 4).clamp(1, 10),
      aisleOrder: order,
      reminderEnabled: asBool(json['reminderEnabled'], false),
      reminderDay: asInt(json['reminderDay'], 6).clamp(1, 7),
      reminderHour: asInt(json['reminderHour'], 9).clamp(0, 23),
      reminderMinute: asInt(json['reminderMinute'], 0).clamp(0, 59),
      darkMode: asBool(json['darkMode'], true),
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
    final List<Dish> dishes = <Dish>[];
    for (final Object? raw in asJsonList(json['dishes'])) {
      if (dishes.length >= maxDishes) {
        break;
      }
      if (raw is Map) {
        dishes.add(Dish.fromJson(asJsonMap(raw)));
      }
    }

    final Map<String, Map<int, String>> plan = <String, Map<int, String>>{};
    asJsonMap(json['plan']).forEach((String week, Object? value) {
      if (!isValidWeekKey(week) || value is! Map) {
        return;
      }
      final Map<int, String> slots = <int, String>{};
      asJsonMap(value).forEach((String key, Object? rawId) {
        final int? slot = int.tryParse(key);
        if (slot != null &&
            slot >= 0 &&
            slot < 21 &&
            rawId is String &&
            rawId.isNotEmpty &&
            rawId.length <= 120) {
          slots[slot] = rawId;
        }
      });
      if (slots.isNotEmpty) {
        plan[week] = slots;
      }
    });

    final Map<String, List<ExtraItem>> extras = <String, List<ExtraItem>>{};
    asJsonMap(json['extras']).forEach((String week, Object? value) {
      if (!isValidWeekKey(week) || value is! List) {
        return;
      }
      final List<ExtraItem> items = <ExtraItem>[];
      for (final Object? raw in value) {
        if (items.length >= maxExtrasPerWeek) {
          break;
        }
        if (raw is! Map) {
          continue;
        }
        final ExtraItem item = ExtraItem.fromJson(asJsonMap(raw));
        if (item.name.isNotEmpty) {
          items.add(item);
        }
      }
      if (items.isNotEmpty) {
        extras[week] = items;
      }
    });

    return AppData(
      dishes: dishes,
      plan: plan,
      extras: extras,
      checked: _weekKeyLists(json['checked']),
      removed: _weekKeyLists(json['removed']),
      settings: AppSettings.fromJson(asJsonMap(json['settings'])),
    );
  }

  AppData copy() {
    return AppData.fromJson(toJson());
  }
}

/// Lit une carte semaine -> liste de clés (articles cochés ou retirés).
Map<String, List<String>> _weekKeyLists(Object? value) {
  final Map<String, List<String>> result = <String, List<String>>{};
  asJsonMap(value).forEach((String week, Object? raw) {
    if (!isValidWeekKey(week) || raw is! List) {
      return;
    }
    final Set<String> seen = <String>{};
    final List<String> keys = <String>[];
    for (final Object? entry in raw) {
      if (keys.length >= maxListPerWeek) {
        break;
      }
      if (entry is String &&
          entry.isNotEmpty &&
          entry.length <= 200 &&
          seen.add(entry)) {
        keys.add(entry);
      }
    }
    if (keys.isNotEmpty) {
      result[week] = keys;
    }
  });
  return result;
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

final Random _idRandom = Random();
int _idCounter = 0;

/// Identifiant unique local, sans aucun service en ligne.
String newId() {
  _idCounter++;
  return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter'
      '${_idRandom.nextInt(9999)}';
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
