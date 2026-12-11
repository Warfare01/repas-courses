import 'package:flutter_test/flutter_test.dart';
import 'package:repas_courses/models.dart';
import 'package:repas_courses/services/sync_result.dart';
import 'package:repas_courses/services/sync_service.dart';
import 'package:repas_courses/store.dart';

AppStore storeWith(String dishName) {
  final AppStore store = AppStore();
  store.data = AppData(
    dishes: <Dish>[
      Dish(
        id: newId(),
        name: dishName,
        category: DishCategory.plat,
        servings: 4,
        ingredients: const <Ingredient>[],
      ),
    ],
  );
  return store;
}

void main() {
  test('la synchronisation fusionne les plats des deux appareils', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host);
    addTearDown(service.stop);

    final SyncSendResult result = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );

    expect(result.isOk, isTrue, reason: result.message);
    expect(result.data!.dishes.length, 2);
    expect(host.data.dishes.length, 2);
  });

  test('un mauvais code est refusé', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host);
    addTearDown(service.stop);
    final String wrongCode = service.code == '000000' ? '111111' : '000000';

    final SyncSendResult result = await SyncService.send(
      data: guest.exportData(),
      address: 'http://127.0.0.1:${service.port}',
      code: wrongCode,
    );

    expect(result.isOk, isFalse);
    expect(result.message, contains('Code faux'));
    expect(host.data.dishes.length, 1);
  });
}
