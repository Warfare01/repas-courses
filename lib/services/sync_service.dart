// Sur ordinateur et sur téléphone, la synchronisation passe par le réseau
// local. Dans le navigateur, un fichier ou le texte restent la seule solution.
export 'sync_service_web.dart' if (dart.library.io) 'sync_service_io.dart';
