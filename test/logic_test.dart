import 'package:flutter_test/flutter_test.dart';
import 'package:repas_courses/models.dart';
import 'package:repas_courses/services/backup_service.dart';
import 'package:repas_courses/shopping.dart';
import 'package:repas_courses/store.dart';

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
}
