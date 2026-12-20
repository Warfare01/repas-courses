import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final SyncSendResult result = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );

    expect(result.isOk, isTrue, reason: result.message);
    expect(result.data!.dishes.length, 2);
    expect(host.data.dishes.length, 2);
    expect(service.code.length, 8);
    expect(RegExp(r'^[0-9]{8}$').hasMatch(service.code), isTrue);
  });

  test('un mauvais code est refusé', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);
    final String wrongCode =
        service.code == '00000000' ? '11111111' : '00000000';

    final SyncSendResult result = await SyncService.send(
      data: guest.exportData(),
      address: 'http://127.0.0.1:${service.port}',
      code: wrongCode,
    );

    expect(result.isOk, isFalse);
    expect(result.message, contains('Code faux'));
    expect(host.data.dishes.length, 1);
  });

  test('un envoi non chiffré est refusé', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));
    final HttpClientRequest request = await client.postUrl(
      Uri.parse('http://127.0.0.1:${service.port}/sync'),
    );
    request.headers.set('x-repas-code', service.code);
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode(<String, dynamic>{
        'code': service.code,
        'data': guest.exportData().toJson(),
      }),
    );
    final HttpClientResponse response = await request.close();
    final String body = await response.transform(utf8.decoder).join();

    expect(response.statusCode, isNot(HttpStatus.ok));
    expect(body, isNot(contains('data')));
    expect(host.data.dishes.length, 1);
  });

  test('les requêtes d\'un navigateur ou mal formées sont refusées', () async {
    final AppStore host = storeWith('Soupe');
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));

    // Une page web (en-tête Origin) ne peut pas parler à la réception.
    final HttpClientRequest originRequest =
        await client.getUrl(Uri.parse('http://127.0.0.1:${service.port}/info'));
    originRequest.headers.set('origin', 'http://exemple.test');
    final HttpClientResponse originResponse = await originRequest.close();
    await originResponse.drain<void>();
    expect(originResponse.statusCode, HttpStatus.forbidden);

    // Un contenu qui n'est pas du JSON est refusé.
    final HttpClientRequest typeRequest = await client.postUrl(
      Uri.parse('http://127.0.0.1:${service.port}/sync'),
    );
    typeRequest.headers.contentType = ContentType.text;
    typeRequest.write('bonjour');
    final HttpClientResponse typeResponse = await typeRequest.close();
    await typeResponse.drain<void>();
    expect(typeResponse.statusCode, HttpStatus.unsupportedMediaType);
    expect(host.data.dishes.length, 1);
  });

  test('des requêtes mal formées ne bloquent pas la réception', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service =
        await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));
    const List<String> bodies = <String>[
      'pas du json',
      '{"bonjour":true}',
      '{"iv":"%%","ct":"x","mac":"y"}',
      '{"iv":"AAAA","ct":"AAAA","mac":"AAAA"}',
    ];
    for (int attempt = 0; attempt < 8; attempt++) {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse('http://127.0.0.1:${service.port}/sync'),
      );
      request.headers.contentType = ContentType.json;
      request.write(bodies[attempt % bodies.length]);
      final HttpClientResponse response = await request.close();
      await response.drain<void>();
      expect(response.statusCode, HttpStatus.badRequest);
    }

    final SyncSendResult result = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );
    expect(result.isOk, isTrue, reason: result.message);
    expect(host.data.dishes.length, 2);
  });

  test('un corps muet est coupé et reçoit une erreur 408', () async {
    final Duration oldIdle = SyncService.bodyIdleTimeout;
    final Duration oldTotal = SyncService.bodyTotalTimeout;
    SyncService.bodyIdleTimeout = const Duration(milliseconds: 300);
    SyncService.bodyTotalTimeout = const Duration(seconds: 5);
    addTearDown(() {
      SyncService.bodyIdleTimeout = oldIdle;
      SyncService.bodyTotalTimeout = oldTotal;
    });
    final AppStore host = storeWith('Soupe');
    final SyncService service =
        await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final Socket socket = await Socket.connect('127.0.0.1', service.port);
    addTearDown(socket.destroy);
    final StringBuffer received = StringBuffer();
    final Completer<void> closed = Completer<void>();
    socket.listen(
      (List<int> data) => received.write(utf8.decode(data, allowMalformed: true)),
      onDone: () {
        if (!closed.isCompleted) closed.complete();
      },
      onError: (Object _) {
        if (!closed.isCompleted) closed.complete();
      },
    );
    socket.write(
      'POST /sync HTTP/1.1\r\nHost: 127.0.0.1\r\n'
      'Content-Type: application/json\r\nContent-Length: 100\r\n\r\n',
    );
    socket.write('{"a":');
    await socket.flush();
    final Stopwatch clock = Stopwatch()..start();
    await closed.future.timeout(const Duration(seconds: 5));

    expect(clock.elapsedMilliseconds, greaterThanOrEqualTo(250));
    expect(clock.elapsedMilliseconds, lessThan(4000));
    expect(received.toString(), contains('408'));
    expect(host.data.dishes.length, 1);
  });

  test('un corps envoyé en petits morceaux est coupé à l\'échéance', () async {
    final Duration oldIdle = SyncService.bodyIdleTimeout;
    final Duration oldTotal = SyncService.bodyTotalTimeout;
    SyncService.bodyIdleTimeout = const Duration(milliseconds: 700);
    SyncService.bodyTotalTimeout = const Duration(milliseconds: 900);
    addTearDown(() {
      SyncService.bodyIdleTimeout = oldIdle;
      SyncService.bodyTotalTimeout = oldTotal;
    });
    final AppStore host = storeWith('Soupe');
    final SyncService service =
        await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);

    final Socket socket = await Socket.connect('127.0.0.1', service.port);
    addTearDown(socket.destroy);
    final StringBuffer received = StringBuffer();
    final Completer<void> closed = Completer<void>();
    socket.listen(
      (List<int> data) => received.write(utf8.decode(data, allowMalformed: true)),
      onDone: () {
        if (!closed.isCompleted) closed.complete();
      },
      onError: (Object _) {
        if (!closed.isCompleted) closed.complete();
      },
    );
    socket.write(
      'POST /sync HTTP/1.1\r\nHost: 127.0.0.1\r\n'
      'Content-Type: application/json\r\nContent-Length: 1000\r\n\r\n',
    );
    // Un espace toutes les 200 ms : jamais 700 ms de silence, mais la durée
    // totale dépasse les 900 ms.
    final Timer ticker = Timer.periodic(
      const Duration(milliseconds: 200),
      (Timer timer) {
        if (closed.isCompleted) {
          timer.cancel();
          return;
        }
        socket.write(' ');
      },
    );
    addTearDown(ticker.cancel);
    final Stopwatch clock = Stopwatch()..start();
    await closed.future.timeout(const Duration(seconds: 5));
    ticker.cancel();

    expect(clock.elapsedMilliseconds, greaterThanOrEqualTo(800));
    expect(clock.elapsedMilliseconds, lessThan(2500));
    expect(received.toString(), contains('408'));
    expect(host.data.dishes.length, 1);
  });

  test('après cinq codes faux, la réception se bloque', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);
    final String wrongCode =
        service.code == '00000000' ? '11111111' : '00000000';

    for (int attempt = 0; attempt < 5; attempt++) {
      final SyncSendResult result = await SyncService.send(
        data: guest.exportData(),
        address: '127.0.0.1:${service.port}',
        code: wrongCode,
      );
      expect(result.isOk, isFalse);
    }
    final SyncSendResult blocked = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );
    expect(blocked.isOk, isFalse);
    expect(blocked.message, contains('Trop d\'essais'));
    expect(host.data.dishes.length, 1);
  });

  test('une rafale de codes faux ne dépasse pas la limite', () async {
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service = await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);
    final String wrongCode =
        service.code == '00000000' ? '11111111' : '00000000';

    final List<SyncSendResult> results = await Future.wait(
      <Future<SyncSendResult>>[
        for (int index = 0; index < 10; index++)
          SyncService.send(
            data: guest.exportData(),
            address: '127.0.0.1:${service.port}',
            code: wrongCode,
          ),
      ],
    );
    final int wrongAttempts = results
        .where((SyncSendResult r) => (r.message ?? '').contains('Code faux'))
        .length;
    final int blocked = results
        .where(
          (SyncSendResult r) => (r.message ?? '').contains('Trop d\'essais'),
        )
        .length;
    expect(wrongAttempts, lessThanOrEqualTo(5));
    expect(blocked, 10 - wrongAttempts);
    expect(host.data.dishes.length, 1);
  });

    test('le blocage se lève après le délai', () async {
    // Horloge simulée : le test ne dépend pas de la vitesse de la machine.
    DateTime fake = DateTime(2026, 1, 1, 12);
    final DateTime Function() oldClock = SyncService.now;
    SyncService.now = () => fake;
    addTearDown(() => SyncService.now = oldClock);
    final AppStore host = storeWith('Soupe');
    final AppStore guest = storeWith('Tarte');
    final SyncService service =
        await SyncService.start(store: host, loopbackOnly: true);
    addTearDown(service.stop);
    final String wrongCode =
        service.code == '00000000' ? '11111111' : '00000000';

    for (int attempt = 0; attempt < 5; attempt++) {
      await SyncService.send(
        data: guest.exportData(),
        address: '127.0.0.1:${service.port}',
        code: wrongCode,
      );
    }
    final SyncSendResult blocked = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );
    expect(blocked.isOk, isFalse);
    expect(blocked.message, contains('Trop d\'essais'));

    fake = fake.add(const Duration(seconds: 31));
    final SyncSendResult after = await SyncService.send(
      data: guest.exportData(),
      address: '127.0.0.1:${service.port}',
      code: service.code,
    );
    expect(after.isOk, isTrue, reason: after.message);
    expect(host.data.dishes.length, 2);
  });
}
