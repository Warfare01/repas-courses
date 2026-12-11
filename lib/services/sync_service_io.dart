import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models.dart';
import '../store.dart';
import 'sync_result.dart';

/// Synchronisation directe entre deux appareils du même réseau Wi-Fi.
///
/// Un appareil ouvre une petite réception (serveur HTTP local), l'autre lui
/// envoie ses données. Aucun serveur extérieur, aucune donnée sur internet.
class SyncService {
  SyncService._(this._server, this.code, this.addresses);

  static const int _preferredPort = 8737;
  static const int _maxBodyBytes = 12 * 1024 * 1024;

  /// Réception en cours sur cet appareil, s'il y en a une.
  static SyncService? current;

  final HttpServer _server;

  /// Code à taper sur l'autre appareil.
  final String code;

  /// Adresses IPv4 de cet appareil sur le réseau local.
  final List<String> addresses;

  /// Vrai hors du navigateur.
  static bool get supported => true;

  int get port => _server.port;

  /// Adresse complète à saisir sur l'autre appareil, par exemple
  /// `http://192.168.1.12:8737`.
  List<String> get urls => addresses
      .map((String ip) => 'http://$ip:$port')
      .toList(growable: false);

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
    final SyncService service =
        SyncService._(server, code, await _localAddresses());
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
      try {
        if (request.method != 'POST' || request.uri.path != '/sync') {
          response.statusCode = HttpStatus.notFound;
          await response.close();
          return;
        }
        if (request.headers.value('x-repas-code') != code) {
          response.statusCode = HttpStatus.forbidden;
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode(<String, String>{'error': 'code'}));
          await response.close();
          return;
        }
        final int length = request.contentLength;
        if (length > _maxBodyBytes) {
          response.statusCode = HttpStatus.requestEntityTooLarge;
          await response.close();
          return;
        }
        final String body = await utf8.decoder.bind(request).join();
        final dynamic decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic> ||
            decoded['data'] is! Map<String, dynamic>) {
          response.statusCode = HttpStatus.badRequest;
          await response.close();
          return;
        }
        final AppData incoming =
            AppData.fromJson(decoded['data'] as Map<String, dynamic>);
        final ImportOutcome outcome = store.importData(incoming, merge: true);
        final Map<String, dynamic> reply = <String, dynamic>{
          'data': store.exportData().toJson(),
          'dishes': outcome.dishCount,
          'meals': outcome.mealCount,
        };
        response.headers.contentType = ContentType.json;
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
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final HttpClientRequest request = await client
          .postUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set('x-repas-code', code.trim());
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode(<String, dynamic>{'code': code.trim(), 'data': data.toJson()}),
      );
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 30));
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode == HttpStatus.forbidden) {
        return SyncSendResult.error(
          'Code faux. Vérifie le code affiché sur l\'autre appareil.',
        );
      }
      if (response.statusCode != HttpStatus.ok) {
        return SyncSendResult.error(
          'L\'autre appareil a répondu avec l\'erreur ${response.statusCode}.',
        );
      }
      final dynamic decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic> ||
          decoded['data'] is! Map<String, dynamic>) {
        return SyncSendResult.error('Réponse illisible de l\'autre appareil.');
      }
      return SyncSendResult.ok(
        AppData.fromJson(decoded['data'] as Map<String, dynamic>),
      );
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

  static Uri? _buildUri(String raw) {
    String text = raw.trim();
    if (text.isEmpty) {
      return null;
    }
    if (!text.contains('://')) {
      text = 'http://$text';
    }
    final Uri? uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    if (uri.path.isEmpty || uri.path == '/') {
      return uri.replace(path: '/sync');
    }
    return uri;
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
    for (int index = 0; index < 6; index++) {
      buffer.write(random.nextInt(10));
    }
    return buffer.toString();
  }
}
