import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../models.dart';
import '../store.dart';
import 'sync_address.dart';
import 'sync_result.dart';

/// Synchronisation directe entre deux appareils du même réseau Wi-Fi.
///
/// Un appareil ouvre une petite réception (serveur local), l'autre lui envoie
/// ses données. Aucun serveur extérieur, aucune donnée sur internet.
///
/// Le serveur n'écoute que sur une seule adresse locale : celle du Wi-Fi ou du
/// câble. Les autres interfaces de l'appareil (VPN, machines virtuelles) ne
/// sont pas exposées.
///
/// Les deux messages sont chiffrés (AES-256-GCM) avec une clé fabriquée à
/// partir du code à 8 chiffres et d'un sel aléatoire : le code ne circule
/// jamais et un appareil du Wi-Fi ne peut pas lire les plats.
class SyncService {
  SyncService._(this._server, this._cipher, this._key, this.code, this.addresses);

  static const int _preferredPort = 8737;
  static const int _maxBodyBytes = 8 * 1024 * 1024;
  static const int _maxInfoBytes = 4096;
  static const int _maxReplyBytes = 16 * 1024 * 1024;
  static const int _maxFailures = 5;
  static const int _maxSources = 64;
  static const int _maxSeenNonces = 512;

  /// Durée du blocage d'un appareil après [_maxFailures] échecs de code.
  /// Modifiable par les tests.
  static Duration lockoutDuration = const Duration(seconds: 30);

  /// Horloge, remplaçable par les tests.
  static DateTime Function() now = DateTime.now;

  /// Délais de lecture du corps d'une requête : inactivité, puis durée
  /// totale. Modifiables par les tests.
  static Duration bodyIdleTimeout = const Duration(seconds: 10);
  static Duration bodyTotalTimeout = const Duration(seconds: 30);

  /// Réception en cours sur cet appareil, s'il y en a une.
  static SyncService? current;

  final HttpServer _server;
  final _SyncCipher _cipher;

  /// Clé de la session, calculée une seule fois à l'ouverture.
  final SecretKey _key;

  /// Codes déjà utilisés, pour refuser un message renvoyé en boucle.
  final LinkedHashSet<String> _seenNonces = LinkedHashSet<String>();

  /// Protection contre les essais de codes au hasard, par adresse source :
  /// un appareil qui se trompe ne bloque pas les autres.
  final Map<String, _Attempts> _attempts = <String, _Attempts>{};

  /// Code à taper sur l'autre appareil.
  final String code;

  /// Adresse IPv4 sur laquelle la réception écoute (une seule).
  final List<String> addresses;

  /// Vrai hors du navigateur.
  static bool get supported => true;

  int get port => _server.port;

  /// Adresse complète à saisir sur l'autre appareil, par exemple
  /// `http://192.168.1.12:8737`.
  List<String> get urls =>
      addresses.map((String ip) => 'http://$ip:$port').toList(growable: false);

  /// Ouvre la réception sur cet appareil.
  ///
  /// [loopbackOnly] sert aux tests : la réception n'écoute alors que sur
  /// `127.0.0.1`, sans adresse à taper sur un autre appareil.
  static Future<SyncService> start({
    required AppStore store,
    void Function(ImportOutcome outcome)? onSynced,
    bool loopbackOnly = false,
  }) async {
    final SyncService? running = current;
    if (running != null) {
      await running.stop();
    }
    final String code = _newCode();
    final InternetAddress? address =
        loopbackOnly ? InternetAddress.loopbackIPv4 : await _primaryAddress();
    final List<String> addresses = <String>[];
    HttpServer server;
    if (address == null) {
      // Pas de réseau local : la réception ne sert à rien, l'écran l'indique.
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } else {
      // Une seule interface : l'adresse choisie, jamais toutes les interfaces.
      try {
        server = await HttpServer.bind(address, _preferredPort);
      } on SocketException {
        server = await HttpServer.bind(address, 0);
      }
      if (!loopbackOnly) {
        addresses.add(address.address);
      }
    }
    final _SyncCipher cipher = _SyncCipher(_randomBytes(16));
    final SecretKey key = await cipher.keyFor(code);
    final SyncService service = SyncService._(
      server,
      cipher,
      key,
      code,
      addresses,
    );
    service._listen(store, onSynced);
    current = service;
    return service;
  }

  /// Ferme la réception de cet appareil.
  Future<void> stop() async {
    if (identical(current, this)) {
      current = null;
    }
    await _server.close(force: true);
  }

  void _listen(AppStore store, void Function(ImportOutcome outcome)? onSynced) {
    _server.listen((HttpRequest request) async {
      final HttpResponse response = request.response;

      Future<void> refuse(int status, String error) async {
        response.statusCode = status;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode(<String, String>{'error': error}));
        await response.close();
      }

      try {
        // Une page web ouverte dans un navigateur ne doit pas pouvoir parler
        // à la réception : seules les applications installées le peuvent.
        if (request.headers.value('origin') != null) {
          await refuse(HttpStatus.forbidden, 'origin');
          return;
        }

        final String path = request.uri.path;

        // Sel de la séance : l'autre appareil en a besoin pour fabriquer la clé.
        if (request.method == 'GET' && path == '/info') {
          response.headers.contentType = ContentType.json;
          response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
          response.write(
            jsonEncode(<String, dynamic>{
              'app': 'repas-courses',
              'v': 1,
              'salt': base64Encode(_cipher.salt),
            }),
          );
          await response.close();
          return;
        }

        if (request.method != 'POST' || path != '/sync') {
          response.statusCode = HttpStatus.notFound;
          await response.close();
          return;
        }

        // Essai réservé tout de suite, avant le premier await : une rafale
        // de requêtes simultanées ne peut pas dépasser la limite.
        final String source =
            request.connectionInfo?.remoteAddress.address ?? 'inconnu';
        final DateTime now = SyncService.now();
        _Attempts? known = _attempts[source];
        if (known == null) {
          if (_attempts.length >= _maxSources) {
            _attempts.removeWhere(
              (String _, _Attempts entry) => !entry.isActive(now),
            );
          }
          if (_attempts.length >= _maxSources) {
            // Limite stricte : au-delà de [_maxSources] appareils suivis,
            // une nouvelle adresse est refusée sans être enregistrée.
            await refuse(HttpStatus.tooManyRequests, 'locked');
            return;
          }
          known = _Attempts();
          _attempts[source] = known;
        }
        final _Attempts attempts = known;
        attempts.expireFailures(now);
        final DateTime? lockedUntil = attempts.lockedUntil;
        if (lockedUntil != null) {
          if (now.isBefore(lockedUntil)) {
            await refuse(HttpStatus.tooManyRequests, 'locked');
            return;
          }
          // Le blocage est fini : on repart de zéro.
          attempts.lockedUntil = null;
          attempts.failures = 0;
        }
        if (attempts.failures + attempts.inFlight >= _maxFailures) {
          // Trop d'essais ratés ou en cours : refus sans prolonger le blocage.
          await refuse(HttpStatus.tooManyRequests, 'locked');
          return;
        }
        attempts.inFlight++;
        bool released = false;
        void release() {
          if (released) {
            return;
          }
          released = true;
          if (attempts.inFlight > 0) {
            attempts.inFlight--;
          }
        }

        try {
          // Une requête mal formée est refusée sans compter comme un essai de
          // code : elle ne peut pas bloquer la réception.
          final String mimeType =
              request.headers.contentType?.mimeType.toLowerCase() ?? '';
          if (mimeType != ContentType.json.mimeType) {
            release();
            await refuse(HttpStatus.unsupportedMediaType, 'type');
            return;
          }

          final int length = request.contentLength;
          if (length > _maxBodyBytes) {
            release();
            await refuse(HttpStatus.requestEntityTooLarge, 'size');
            return;
          }

          List<int>? rawBody;
          try {
            // 10 s sans rien recevoir, et 30 s au total même si l'appareil
            // envoie de petits morceaux pour rester ouvert.
            rawBody = await _readBytes(
              request,
              _maxBodyBytes,
              idleTimeout: bodyIdleTimeout,
              totalTimeout: bodyTotalTimeout,
            );
          } on TimeoutException {
            release();
            await refuse(HttpStatus.requestTimeout, 'timeout');
            return;
          }
          if (rawBody == null) {
            release();
            await refuse(HttpStatus.requestEntityTooLarge, 'size');
            return;
          }

          dynamic decoded;
          try {
            decoded = jsonDecode(utf8.decode(rawBody));
          } on FormatException {
            release();
            await refuse(HttpStatus.badRequest, 'format');
            return;
          }

          final _Opened opened = await _SyncCipher.open(decoded, _key);
          final Map<String, dynamic>? message = opened.message;
          if (message == null) {
            release();
            if (opened.malformed) {
              // Enveloppe illisible : refusée, sans compter comme un essai.
              await refuse(HttpStatus.badRequest, 'format');
              return;
            }
            // Seul un échec de déchiffrement compte comme essai de code :
            // code faux, ou message modifié en route.
            attempts.failures++;
            attempts.lastFailure = now;
            if (attempts.failures >= _maxFailures) {
              attempts.failures = 0;
              attempts.lastFailure = null;
              attempts.lockedUntil = now.add(lockoutDuration);
            }
            await refuse(HttpStatus.forbidden, 'code');
            return;
          }

          // Le message s'ouvre : l'appareil connaît le code.
          release();
          attempts.failures = 0;

          final dynamic nonce = message['nonce'];
          if (nonce is! String ||
              nonce.isEmpty ||
              nonce.length > 120 ||
              !_seenNonces.add(nonce)) {
            await refuse(HttpStatus.forbidden, 'replay');
            return;
          }
          if (_seenNonces.length > _maxSeenNonces) {
            _seenNonces.remove(_seenNonces.first);
          }

          final dynamic payload = message['data'];
          if (payload is! Map<String, dynamic>) {
            await refuse(HttpStatus.badRequest, 'data');
            return;
          }

          final AppData incoming = AppData.fromJson(payload);
          final ImportOutcome outcome = store.importData(incoming, merge: true);
          final Map<String, dynamic> reply = await _SyncCipher.seal(
            <String, dynamic>{
              'nonce': nonce,
              'data': store.exportData().toJson(),
              'dishes': outcome.dishCount,
              'meals': outcome.mealCount,
            },
            _key,
          );
          response.headers.contentType = ContentType.json;
          response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
          response.write(jsonEncode(reply));
          await response.close();
          onSynced?.call(outcome);
        } finally {
          release();
        }
      } catch (_) {
        response.statusCode = HttpStatus.internalServerError;
        try {
          await response.close();
        } catch (_) {
          // La connexion est peut-être déjà fermée.
        }
      }
    });
  }

  /// Envoie les données à un appareil qui attend sur le réseau local.
  static Future<SyncSendResult> send({
    required AppData data,
    required String address,
    required String code,
  }) async {
    final Uri? uri = _buildUri(address);
    if (uri == null) {
      return SyncSendResult.error(
        'Adresse invalide. Exemple : 192.168.1.12:8737',
      );
    }
    const String unreadable = 'Réponse illisible de l\'autre appareil.';
    final String trimmedCode = code.trim();
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..idleTimeout = const Duration(seconds: 5);
    try {
      // 1. Sel de la séance sur l'autre appareil.
      final HttpClientRequest infoRequest = await client
          .getUrl(uri.replace(path: '/info'))
          .timeout(const Duration(seconds: 10));
      final HttpClientResponse infoResponse =
          await infoRequest.close().timeout(const Duration(seconds: 15));
      if (infoResponse.statusCode == HttpStatus.notFound) {
        await infoResponse.drain<void>();
        return SyncSendResult.error(
          'L\'autre appareil n\'utilise pas la même version de l\'application. '
          'Mets à jour les deux appareils, puis réessaie.',
        );
      }
      if (infoResponse.statusCode != HttpStatus.ok) {
        await infoResponse.drain<void>();
        return SyncSendResult.error(
          'L\'autre appareil a répondu avec l\'erreur '
          '${infoResponse.statusCode}.',
        );
      }
      final String? infoText = await _readResponseText(
        infoResponse,
        _maxInfoBytes,
      );
      final dynamic info = infoText == null ? null : _tryJson(infoText);
      if (info is! Map<String, dynamic> || info['salt'] is! String) {
        return SyncSendResult.error(unreadable);
      }
      final List<int> salt;
      try {
        salt = base64Decode(info['salt'] as String);
      } on FormatException {
        return SyncSendResult.error(unreadable);
      }

      // 2. Clé secrète à partir du code, puis envoi chiffré.
      final _SyncCipher cipher = _SyncCipher(salt);
      final SecretKey key = await cipher.keyFor(trimmedCode);
      final String nonce = base64Encode(_randomBytes(16));
      final Map<String, dynamic> body = await _SyncCipher.seal(
        <String, dynamic>{'nonce': nonce, 'data': data.toJson()},
        key,
      );
      final HttpClientRequest request = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      request.write(jsonEncode(body));
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 30));
      final String text =
          await _readResponseText(response, _maxReplyBytes) ?? '';
      if (response.statusCode == HttpStatus.forbidden) {
        final dynamic error = _tryJson(text);
        if (error is Map<String, dynamic> && error['error'] == 'replay') {
          return SyncSendResult.error(
            'Ce message a déjà été reçu par l\'autre appareil.',
          );
        }
        return SyncSendResult.error(
          'Code faux. Vérifie le code affiché sur l\'autre appareil.',
        );
      }
      if (response.statusCode == HttpStatus.tooManyRequests) {
        return SyncSendResult.error(
          'Trop d\'essais sur l\'autre appareil. Attends 30 secondes, '
          'puis réessaie.',
        );
      }
      if (response.statusCode != HttpStatus.ok) {
        return SyncSendResult.error(
          'L\'autre appareil a répondu avec l\'erreur ${response.statusCode}.',
        );
      }

      // 3. Réponse chiffrée avec la même clé.
      final _Opened opened = await _SyncCipher.open(_tryJson(text), key);
      final Map<String, dynamic>? reply = opened.message;
      if (reply == null || reply['nonce'] != nonce) {
        return SyncSendResult.error(unreadable);
      }
      final dynamic payload = reply['data'];
      if (payload is! Map<String, dynamic>) {
        return SyncSendResult.error(unreadable);
      }
      return SyncSendResult.ok(AppData.fromJson(payload));
    } on TimeoutException {
      return SyncSendResult.error(
        'L\'autre appareil ne répond pas. Vérifie qu\'il attend et que le '
        'Wi-Fi est le même.',
      );
    } on SocketException {
      return SyncSendResult.error(
        'Appareil introuvable. Vérifie l\'adresse et le Wi-Fi.',
      );
    } catch (error) {
      return SyncSendResult.error('Échec de l\'envoi : $error');
    } finally {
      client.close(force: true);
    }
  }

  static dynamic _tryJson(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  static Uri? _buildUri(String raw) {
    String text = raw.trim();
    if (text.isEmpty || text.length > 220) {
      return null;
    }
    if (!text.contains('://')) {
      text = 'http://$text';
    }
    final Uri? uri = Uri.tryParse(text);
    if (uri == null ||
        uri.scheme != 'http' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri.replace(path: '/sync', query: null, fragment: null);
  }

  /// Choisit l'adresse locale de la réception (voir [pickSyncAddress]).
  static Future<InternetAddress?> _primaryAddress() async {
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      return pickSyncAddress(
        interfaces.map(
          (NetworkInterface interface) =>
              SyncInterface(interface.name, interface.addresses),
        ),
      );
    } catch (_) {
      // Pas de réseau : aucune adresse, l'écran l'indique.
      return null;
    }
  }

  static String _newCode() {
    final Random random = Random.secure();
    final StringBuffer buffer = StringBuffer();
    for (int index = 0; index < 8; index++) {
      buffer.write(random.nextInt(10));
    }
    return buffer.toString();
  }
}

/// Lit un flux d'octets sans jamais dépasser [maxBytes].
///
/// - [idleTimeout] : délai maximal sans recevoir un octet ;
/// - [totalTimeout] : durée maximale de toute la lecture, même si des petits
///   morceaux arrivent sans arrêt.
///
/// Renvoie `null` si le flux est trop gros ou coupé, et lève [TimeoutException]
/// si l'un des délais est dépassé.
Future<List<int>?> _readBytes(
  Stream<List<int>> stream,
  int maxBytes, {
  Duration? idleTimeout,
  Duration? totalTimeout,
}) {
  final BytesBuilder builder = BytesBuilder(copy: false);
  final Completer<List<int>?> completer = Completer<List<int>?>();
  Timer? idleTimer;
  Timer? totalTimer;

  // Résultat déjà décidé : la suite du flux est ignorée. On ne coupe pas
  // l'abonnement tout de suite, pour que l'appelant puisse encore envoyer sa
  // réponse (408, 413) avant que la connexion ne se ferme.
  bool decided = false;
  void decide(List<int>? result, Object? error) {
    if (decided) {
      return;
    }
    decided = true;
    idleTimer?.cancel();
    totalTimer?.cancel();
    if (error != null) {
      completer.completeError(error);
    } else {
      completer.complete(result);
    }
  }

  void armIdle() {
    idleTimer?.cancel();
    if (idleTimeout == null || decided) {
      return;
    }
    idleTimer = Timer(idleTimeout, () {
      decide(null, TimeoutException('Lecture inactive', idleTimeout));
    });
  }

  stream.listen(
    (List<int> chunk) {
      if (decided) {
        return;
      }
      if (builder.length + chunk.length > maxBytes) {
        decide(null, null);
        return;
      }
      builder.add(chunk);
      armIdle();
    },
    onError: (Object _) => decide(null, null),
    onDone: () {
      if (!decided) {
        decide(builder.takeBytes(), null);
      }
    },
    cancelOnError: true,
  );
  if (totalTimeout != null) {
    totalTimer = Timer(totalTimeout, () {
      decide(null, TimeoutException('Lecture trop longue', totalTimeout));
    });
  }
  armIdle();
  return completer.future;
}

/// Lit une réponse texte avec une limite de taille et de durée.
Future<String?> _readResponseText(
  HttpClientResponse response,
  int maxBytes, {
  Duration idleTimeout = const Duration(seconds: 15),
  Duration totalTimeout = const Duration(seconds: 60),
}) async {
  final List<int>? bytes = await _readBytes(
    response,
    maxBytes,
    idleTimeout: idleTimeout,
    totalTimeout: totalTimeout,
  );
  if (bytes == null) {
    return null;
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// Chiffrement de l'échange entre deux appareils.
///
/// Le code à 8 chiffres ne circule jamais. Il fabrique une clé avec
/// PBKDF2-HMAC-SHA256 et un sel aléatoire, puis les messages passent en
/// AES-256-GCM : sans le code, un appareil du Wi-Fi ne peut pas lire les plats,
/// et un message modifié est refusé.
class _SyncCipher {
  _SyncCipher(this.salt);

  /// Nombre de tours de PBKDF2 : ralentit un essai de codes au hasard.
  static const int _iterations = 210000;

  static final AesGcm _aes = AesGcm.with256bits();
  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  final List<int> salt;

  Future<SecretKey> keyFor(String code) {
    return _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(code)),
      nonce: salt,
    );
  }

  /// Chiffre un message et renvoie son enveloppe en JSON.
  static Future<Map<String, dynamic>> seal(
    Map<String, dynamic> payload,
    SecretKey key,
  ) async {
    final SecretBox box = await _aes.encrypt(
      utf8.encode(jsonEncode(payload)),
      secretKey: key,
    );
    return <String, dynamic>{
      'iv': base64Encode(box.nonce),
      'ct': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    };
  }

  /// Ouvre une enveloppe reçue.
  ///
  /// - [malformed] : l'enveloppe n'a pas la bonne forme (pas de déchiffrement
  ///   tenté, ce n'est pas un essai de code) ;
  /// - [refused] : le déchiffrement échoue (code faux, ou message modifié) ;
  /// - sinon [message] contient le message clair.
  static Future<_Opened> open(dynamic raw, SecretKey key) async {
    if (raw is! Map<String, dynamic>) {
      return const _Opened.malformed();
    }
    final dynamic iv = raw['iv'];
    final dynamic cipherText = raw['ct'];
    final dynamic mac = raw['mac'];
    if (iv is! String || cipherText is! String || mac is! String) {
      return const _Opened.malformed();
    }
    final List<int> ivBytes;
    final List<int> cipherBytes;
    final List<int> macBytes;
    try {
      ivBytes = base64Decode(iv);
      cipherBytes = base64Decode(cipherText);
      macBytes = base64Decode(mac);
    } on FormatException {
      return const _Opened.malformed();
    }
    if (ivBytes.length != _aes.nonceLength ||
        macBytes.length != _aes.macAlgorithm.macLength) {
      return const _Opened.malformed();
    }
    final List<int> clear;
    try {
      clear = await _aes.decrypt(
        SecretBox(cipherBytes, nonce: ivBytes, mac: Mac(macBytes)),
        secretKey: key,
      );
    } catch (_) {
      return const _Opened.refused();
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(clear));
    } on FormatException {
      decoded = null;
    }
    return _Opened.ok(
      decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
    );
  }
}

/// Résultat de l'ouverture d'une enveloppe chiffrée.
class _Opened {
  const _Opened.ok(Map<String, dynamic> this.message)
      : malformed = false;
  const _Opened.malformed()
      : message = null,
        malformed = true;
  const _Opened.refused()
      : message = null,
        malformed = false;

  final Map<String, dynamic>? message;
  final bool malformed;
}

/// Essais d'envoi d'une même adresse source.
class _Attempts {
  /// Échecs de déchiffrement depuis le dernier envoi réussi.
  int failures = 0;

  /// Requêtes en cours de traitement (réservées avant toute attente).
  int inFlight = 0;

  DateTime? lockedUntil;

  /// Date du dernier échec : un échec ancien ne compte plus.
  DateTime? lastFailure;

  /// Oublie les échecs plus vieux que la durée d'un blocage.
  void expireFailures(DateTime now) {
    final DateTime? last = lastFailure;
    if (failures > 0 &&
        (last == null ||
            now.difference(last) >= SyncService.lockoutDuration)) {
      failures = 0;
      lastFailure = null;
    }
  }

  bool isActive(DateTime now) {
    expireFailures(now);
    return inFlight > 0 ||
        failures > 0 ||
        (lockedUntil != null && now.isBefore(lockedUntil!));
  }
}

List<int> _randomBytes(int length) {
  final Random random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}
