import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../models.dart';
import '../store.dart';
import 'sync_result.dart';

/// Synchronisation directe entre deux appareils du même réseau Wi-Fi.
///
/// Un appareil ouvre une petite réception (serveur local), l'autre lui envoie
/// ses données. Aucun serveur extérieur, aucune donnée sur internet.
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

  /// Durée du blocage d'un appareil après [_maxFailures] essais ratés.
  /// Modifiable par les tests.
  static Duration lockoutDuration = const Duration(seconds: 30);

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

  /// Adresses IPv4 de cet appareil sur le réseau local.
  final List<String> addresses;

  /// Vrai hors du navigateur.
  static bool get supported => true;

  int get port => _server.port;

  /// Adresse complète à saisir sur l'autre appareil, par exemple
  /// `http://192.168.1.12:8737`.
  List<String> get urls =>
      addresses.map((String ip) => 'http://$ip:$port').toList(growable: false);

  /// Ouvre la réception sur cet appareil.
  static Future<SyncService> start({
    required AppStore store,
    void Function(ImportOutcome outcome)? onSynced,
  }) async {
    final SyncService? running = current;
    if (running != null) {
      await running.stop();
    }
    final String code = _newCode();
    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.anyIPv4, _preferredPort);
    } on SocketException {
      server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    }
    final _SyncCipher cipher = _SyncCipher(_randomBytes(16));
    final SecretKey key = await cipher.keyFor(code);
    final SyncService service = SyncService._(
      server,
      cipher,
      key,
      code,
      await _localAddresses(),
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
        final DateTime now = DateTime.now();
        if (_attempts.length >= _maxSources) {
          _attempts.removeWhere(
            (String _, _Attempts entry) => !entry.isActive(now),
          );
        }
        final _Attempts attempts =
            _attempts.putIfAbsent(source, _Attempts.new);
        final DateTime? lockedUntil = attempts.lockedUntil;
        if (lockedUntil != null && now.isBefore(lockedUntil)) {
          await refuse(HttpStatus.tooManyRequests, 'locked');
          return;
        }
        if (lockedUntil != null) {
          // Le blocage est fini : on repart de zéro.
          attempts.lockedUntil = null;
          attempts.failures = 0;
        }
        if (attempts.failures >= _maxFailures) {
          attempts.failures = 0;
          attempts.lockedUntil = now.add(lockoutDuration);
          await refuse(HttpStatus.tooManyRequests, 'locked');
          return;
        }
        attempts.failures++;

        final String mimeType =
            request.headers.contentType?.mimeType.toLowerCase() ?? '';
        if (mimeType != ContentType.json.mimeType) {
          await refuse(HttpStatus.unsupportedMediaType, 'type');
          return;
        }

        final int length = request.contentLength;
        if (length > _maxBodyBytes) {
          await refuse(HttpStatus.requestEntityTooLarge, 'size');
          return;
        }

        final List<int>? rawBody = await _readBytes(request, _maxBodyBytes);
        if (rawBody == null) {
          await refuse(HttpStatus.requestEntityTooLarge, 'size');
          return;
        }

        dynamic decoded;
        try {
          decoded = jsonDecode(utf8.decode(rawBody));
        } on FormatException {
          await refuse(HttpStatus.badRequest, 'format');
          return;
        }

        final Map<String, dynamic>? message = await _SyncCipher.open(
          decoded,
          _key,
        );
        if (message == null) {
          // Le message ne s'ouvre pas : code faux, ou message modifié en route.
          // L'essai reste compté jusqu'au prochain envoi réussi.
          await refuse(HttpStatus.forbidden, 'code');
          return;
        }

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
        attempts.failures = 0;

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
      final Map<String, dynamic>? reply = await _SyncCipher.open(
        _tryJson(text),
        key,
      );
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

  static Future<List<String>> _localAddresses() async {
    final List<String> result = <String>[];
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (NetworkInterface interface in interfaces) {
        for (InternetAddress address in interface.addresses) {
          if (address.address.startsWith('169.254.')) {
            continue;
          }
          result.add(address.address);
        }
      }
    } catch (_) {
      // Pas de réseau : la liste reste vide, l'écran l'indique.
    }
    return result;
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
Future<List<int>?> _readBytes(Stream<List<int>> stream, int maxBytes) async {
  final BytesBuilder builder = BytesBuilder(copy: false);
  try {
    await for (final List<int> chunk in stream) {
      if (builder.length + chunk.length > maxBytes) {
        return null;
      }
      builder.add(chunk);
    }
  } catch (_) {
    return null;
  }
  return builder.takeBytes();
}

/// Lit une réponse texte avec une limite de taille.
Future<String?> _readResponseText(
  HttpClientResponse response,
  int maxBytes,
) async {
  final List<int>? bytes = await _readBytes(response, maxBytes);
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

  /// Ouvre une enveloppe reçue. Renvoie `null` si le code est faux ou si le
  /// message a été modifié en route.
  static Future<Map<String, dynamic>?> open(
    dynamic raw,
    SecretKey key,
  ) async {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final dynamic iv = raw['iv'];
    final dynamic cipherText = raw['ct'];
    final dynamic mac = raw['mac'];
    if (iv is! String || cipherText is! String || mac is! String) {
      return null;
    }
    try {
      final List<int> clear = await _aes.decrypt(
        SecretBox(
          base64Decode(cipherText),
          nonce: base64Decode(iv),
          mac: Mac(base64Decode(mac)),
        ),
        secretKey: key,
      );
      final dynamic decoded = jsonDecode(utf8.decode(clear));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}

/// Essais d'envoi d'une même adresse source.
class _Attempts {
  int failures = 0;
  DateTime? lockedUntil;

  bool isActive(DateTime now) =>
      failures > 0 || (lockedUntil != null && now.isBefore(lockedUntil!));
}

List<int> _randomBytes(int length) {
  final Random random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}
