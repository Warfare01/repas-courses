import '../models.dart';

/// Résultat d'un envoi vers un autre appareil.
class SyncSendResult {
  SyncSendResult._({this.data, this.message});

  factory SyncSendResult.ok(AppData data) => SyncSendResult._(data: data);

  factory SyncSendResult.error(String message) =>
      SyncSendResult._(message: message);

  /// Données reçues de l'autre appareil, déjà fusionnées.
  final AppData? data;

  /// Message à afficher quand l'envoi échoue.
  final String? message;

  bool get isOk => data != null;
}
