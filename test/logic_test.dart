import 'package:flutter_test/flutter_test.dart';
import 'package:repas_courses/models.dart';
import 'package:repas_courses/services/backup_service.dart';
import 'package:repas_courses/shopping.dart';
import 'package:repas_courses/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final Dish gratin = Dish(
    id: 'd1',
    name: 'Gratin',
    category: DishCategory.plat,
    servings: 4,
    ingredients: <Ingredient>[
      Ingredient(
          name: 'Pommes de terre',
          quantity: 1000,
          unit: Unit.g,
          aisle: Aisle.fruitsLegumes),
      Ingredient(
          name: 'Lait', quantity: 500, unit: Unit.ml, aisle: Aisle.cremerie),
      Ingredient(
          name: 'Œufs', quantity: 2, unit: Unit.piece, aisle: Aisle.cremerie),
    ],
  );
  final Dish soupe = Dish(
    id: 'd2',
    name: 'Soupe',
    category: DishCategory.entree,
    servings: 2,
    ingredients: <Ingredient>[
      Ingredient(
          name: 'Pommes de terre',
          quantity: 0.5,
          unit: Unit.kg,
          aisle: Aisle.fruitsLegumes),
      Ingredient(
          name: 'Lait', quantity: 250, unit: Unit.ml, aisle: Aisle.cremerie),
    ],
  );
  final DateTime week = startOfWeek(DateTime(2026, 12, 9));

  test('conversions lisibles', () {
    expect(formatQuantity(1000, Unit.g), '1 kg');
    expect(formatQuantity(1500, Unit.ml), '1,5 l');
    expect(formatQuantity(2, Unit.piece), '2 pièces');
  });

  test('quantités additionnées et adaptées aux portions', () {
    final AppData data = AppData(dishes: <Dish>[gratin, soupe]);
    data.settings.servings = 2;
    data.plan[weekKey(week)] = <int, String>{0: 'd1', 3: 'd1', 6: 'd2'};

    final List<ShoppingLine> lines = allShoppingLines(data, week);
    ShoppingLine find(String name) =>
        lines.firstWhere((ShoppingLine l) => l.name == name);

    // Gratin à 2 portions = moitié, deux fois. Soupe à 2 portions.
    expect(find('Pommes de terre').quantity, 1500);
    expect(find('Lait').quantity, 750);
    expect(find('Œufs').quantity, 2);
    expect(find('Œufs').quantityLabel, '2 pièces');

    final WeekSummary summary = weekSummary(data, week);
    expect(summary.planned, 3);
    expect(summary.empty, 18);
  });

  test('ordre des rayons', () {
    final AppData data = AppData(dishes: <Dish>[gratin, soupe]);
    data.settings.servings = 4;
    data.plan[weekKey(week)] = <int, String>{0: 'd1'};
    expect(buildShoppingGroups(data, week).first.aisle, Aisle.fruitsLegumes);

    data.settings.aisleOrder = <Aisle>[
      Aisle.cremerie,
      ...Aisle.values.where((Aisle a) => a != Aisle.cremerie),
    ];
    expect(buildShoppingGroups(data, week).first.aisle, Aisle.cremerie);
  });

  test('fusion et remplacement à l\'import', () {
    final AppData local = AppData(dishes: <Dish>[gratin]);
    local.plan[weekKey(week)] = <int, String>{0: 'd1'};
    final AppStore store = AppStore()..data = local;

    final AppData incoming = AppData(dishes: <Dish>[soupe, gratin]);
    incoming.plan[weekKey(week)] = <int, String>{3: 'd2', 6: 'd1'};
    final ImportOutcome merged = store.importData(incoming, merge: true);

    expect(store.data.dishes.length, 2);
    expect(store.data.plan[weekKey(week)]!.length, 3);
    expect(merged.mealCount, 2);
    expect(merged.dishCount, 2);

    final AppStore store2 = AppStore()
      ..data = AppData(dishes: <Dish>[gratin]);
    store2.importData(incoming, merge: false);
    expect(store2.data.dishes.length, 2);
    expect(store2.data.plan[weekKey(week)]!.length, 2);
  });

  test('texte copié puis collé', () {
    final AppData data = AppData(dishes: <Dish>[gratin]);
    data.settings.servings = 4;
    data.plan[weekKey(week)] = <int, String>{0: 'd1'};

    final String text = BackupService.encodeText(data);
    expect(text.contains('REPAS-CODE:'), isTrue);

    final AppData? back = BackupService.decodeText(text);
    expect(back, isNotNull);
    expect(back!.dishes.length, 1);
    expect(back.plan[weekKey(week)]!.length, 1);
  });

  test('liste de courses: achat et vidage', () {
    final AppData data = AppData(dishes: <Dish>[gratin, soupe]);
    data.settings.servings = 4;
    data.plan[weekKey(week)] = <int, String>{0: 'd1'};
    final AppStore store = AppStore()..data = data;

    final ShoppingLine first = allShoppingLines(store.data, week).first;
    store.toggleLine(week, first);
    expect(
      allShoppingLines(store.data, week)
          .firstWhere((ShoppingLine l) => l.key == first.key)
          .checked,
      isTrue,
    );

    store.clearBought(week);
    expect(
      allShoppingLines(store.data, week)
          .where((ShoppingLine l) => l.key == first.key),
      isEmpty,
    );

    store.clearShopping(week);
    expect(allShoppingLines(store.data, week), isEmpty);
  });

  test('remplir les repas vides et copier la semaine', () {
    final Dish breakfast = Dish(
      id: 'd3',
      name: 'Porridge',
      category: DishCategory.petitDejeuner,
      servings: 4,
      ingredients: <Ingredient>[],
    );
    final AppStore store = AppStore()
      ..data = AppData(dishes: <Dish>[gratin, soupe, breakfast]);
    expect(store.fillEmptyMeals(week), 21);
    expect(store.slotsOf(week).length, 21);
    expect(
      store.dishById(store.slotsOf(week)[0])!.category,
      DishCategory.petitDejeuner,
    );
    expect(store.fillEmptyMeals(week), 0);

    final DateTime nextWeek = week.add(const Duration(days: 7));
    expect(store.copyWeekFromPrevious(nextWeek), 21);
    expect(store.slotsOf(nextWeek), store.slotsOf(week));
  });

  test('favoris et étapes sont conservés', () {
    final Dish dish = Dish(
      id: 'd4',
      name: 'Crêpes',
      category: DishCategory.dessert,
      servings: 4,
      ingredients: <Ingredient>[],
      steps: <String>['Mélanger la pâte.', 'Cuire 2 minutes.'],
      favorite: true,
    );
    final Dish copy = Dish.fromJson(dish.toJson());
    expect(copy.steps, dish.steps);
    expect(copy.favorite, isTrue);
    expect(dish.copy().steps.length, 2);
  });

  test('les données abîmées sont nettoyées', () {
    final AppData data = AppData.fromJson(<String, dynamic>{
      'dishes': <dynamic>[
        <String, dynamic>{
          'id': 'x1',
          'name': 'A' * 200,
          'servings': 9999,
          'ingredients': <dynamic>[
            <String, dynamic>{
              'name': 'Sel',
              'quantity': -4,
              'unit': 'g',
              'aisle': 'epicerie',
            },
          ],
        },
      ],
      'plan': <String, dynamic>{
        'pas-une-date': <String, dynamic>{'0': 'x1'},
        '2026-12-07': <String, dynamic>{'0': 'x1', '99': 'x1'},
      },
    });
    expect(data.dishes.single.name.length, maxDishNameLength);
    expect(data.dishes.single.servings, 50);
    expect(data.dishes.single.ingredients.single.quantity, 1);
    expect(data.plan.keys.toList(), <String>['2026-12-07']);
    expect(data.plan['2026-12-07']!.keys.toList(), <int>[0]);
  });

  test('retirer une ligne de la liste de courses', () {
    final AppData data = AppData(dishes: <Dish>[gratin]);
    data.settings.servings = 4;
    data.plan[weekKey(week)] = <int, String>{0: 'd1'};
    final AppStore store = AppStore()..data = data;
    final ShoppingLine first = allShoppingLines(store.data, week).first;
    store.removeLine(week, first);
    expect(
      allShoppingLines(store.data, week)
          .where((ShoppingLine l) => l.key == first.key),
      isEmpty,
    );

    final ExtraItem extra = ExtraItem(
      id: 'e1',
      name: 'Papier toilette',
      quantity: 2,
      unit: Unit.piece,
      aisle: Aisle.hygiene,
    );
    store.addExtra(week, extra);
    final ShoppingLine extraLine = allShoppingLines(store.data, week)
        .firstWhere((ShoppingLine l) => l.isExtra);
    store.removeLine(week, extraLine);
    expect(store.data.extras[weekKey(week)], isNull);
  });

  test('un texte trop long est refusé', () {
    expect(
      BackupService.decodeText('x' * (BackupService.maxTextLength + 1)),
      isNull,
    );
  });

  test('des types inattendus ne cassent pas la lecture', () {
    final AppData data = AppData.fromJson(<String, dynamic>{
      'dishes': <dynamic>[
        <String, dynamic>{
          'id': 12,
          'name': 'Plat',
          'category': 5,
          'servings': '4',
          'favorite': 'yes',
          'ingredients': 'x',
          'steps': <dynamic>[1, 'Étape', ''],
        },
        <String, dynamic>{
          'name': 'Soupe',
          'ingredients': <dynamic>[
            <String, dynamic>{
              'name': 'Eau',
              'quantity': '2',
              'unit': 5,
              'aisle': 7,
            },
          ],
        },
        'pas un plat',
      ],
      'plan': <dynamic>[],
      'extras': <String, dynamic>{'2026-12-07': 'x'},
      'checked': 'x',
      'removed': <String, dynamic>{
        '2026-13-40': <dynamic>['a'],
      },
      'settings': <dynamic>['x'],
    });
    expect(data.dishes.length, 2);
    expect(data.dishes.first.servings, 4);
    expect(data.dishes.first.favorite, isFalse);
    expect(data.dishes.first.category, DishCategory.autre);
    expect(data.dishes.first.steps, <String>['Étape']);
    expect(data.dishes[1].ingredients.single.quantity, 2);
    expect(data.plan, isEmpty);
    expect(data.extras, isEmpty);
    expect(data.checked, isEmpty);
    expect(data.removed, isEmpty);
    expect(data.settings.servings, 4);
  });

  test('un stockage illisible n\'est pas écrasé', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'repas_courses_data_v1': '{données abîmées',
    });
    final AppStore store = AppStore();
    await store.load();
    expect(store.data.dishes, isNotEmpty);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('repas_courses_data_v1'), '{données abîmées');
  });

  test('la limite de plats est respectée', () {
    final AppStore store = AppStore()
      ..data = AppData(
        dishes: List<Dish>.generate(
          maxDishes,
          (int i) => Dish(
            id: 'p$i',
            name: 'Plat $i',
            category: DishCategory.plat,
            servings: 4,
            ingredients: <Ingredient>[],
          ),
        ),
      );
    expect(
      store.addDish(
        Dish(
          id: 'extra',
          name: 'En trop',
          category: DishCategory.plat,
          servings: 4,
          ingredients: <Ingredient>[],
        ),
      ),
      isFalse,
    );
    expect(store.data.dishes.length, maxDishes);
  });
}
