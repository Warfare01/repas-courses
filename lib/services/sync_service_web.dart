import '../models.dart';
import '../store.dart';
import 'sync_result.dart';

/// Dans le navigateur, la réception réseau n'est pas possible.
class SyncService {
  SyncService._();

  static SyncService? current;

  final String code = '';
  final List<String> addresses = const <String>[];

  static bool get supported => false;

  int get port => 0;

  List<String> get urls => const <String>[];

  static Future<SyncService> start({
    required AppStore store,
    void Function(ImportOutcome outcome)? onSynced,
  }) async {
    throw UnsupportedError('La synchronisation est indisponible ici.');
  }

  Future<void> stop() async {}

  static Future<SyncSendResult> send({
    required AppData data,
    required String address,
    required String code,
  }) async {
    return SyncSendResult.error(
      'La synchronisation fonctionne dans l\'application installée, pas dans '
      'le navigateur.',
    );
  }
}
