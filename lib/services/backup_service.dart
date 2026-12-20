import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models.dart';
import '../shopping.dart';

/// Transfert des données d'un appareil à un autre, sans internet.
class TransferResult {
  TransferResult({
    required this.dishCount,
    required this.mealCount,
    this.message,
    this.cancelled = false,
  });

  final int dishCount;
  final int mealCount;
  final String? message;
  final bool cancelled;
}

class BackupService {
  static const String _codeMarker = 'REPAS-CODE:';

  /// Taille maximale lue depuis un fichier ou un texte collé : un fichier
  /// abîmé ne peut pas faire consommer toute la mémoire de l'appareil.
  static const int maxImportBytes = 5 * 1024 * 1024;
  static const int maxTextLength = maxImportBytes;

  static String fileContent(AppData data) {
    return const JsonEncoder.withIndent('  ').convert(data.toJson());
  }

  static String suggestedFileName() {
    return 'repas-et-courses-${dateKey(DateTime.now())}.json';
  }

  /// Crée un fichier de sauvegarde, choisi par la personne.
  static Future<TransferResult> exportFile(AppData data) async {
    final int dishCount = data.dishes.length;
    final int mealCount = plannedMeals(data);
    try {
      final Uri? uri = await FilePicker.saveFile(
        dialogTitle: 'Enregistrer la sauvegarde',
        fileName: suggestedFileName(),
        mimeType: 'application/json',
        bytes: Uint8List.fromList(utf8.encode(fileContent(data))),
      );
      if (uri == null) {
        return TransferResult(
          dishCount: dishCount,
          mealCount: mealCount,
          cancelled: true,
          message: 'Export annulé.',
        );
      }
      return TransferResult(
        dishCount: dishCount,
        mealCount: mealCount,
        message: 'Fichier exporté : $dishCount plats et $mealCount repas.',
      );
    } catch (error) {
      return TransferResult(
        dishCount: 0,
        mealCount: 0,
        message: 'Impossible de créer le fichier : $error',
      );
    }
  }

  /// Lit un fichier de sauvegarde choisi par la personne.
  /// Lève [FormatException] si le fichier est trop volumineux.
  static Future<AppData?> pickImportFile() async {
    final PlatformFile? file = await FilePicker.pickFile(
      dialogTitle: 'Choisir une sauvegarde',
      type: FileType.custom,
      allowedExtensions: <String>['json', 'txt'],
    );
    if (file == null) {
      return null;
    }
    const FormatException tooLarge =
        FormatException('Fichier trop volumineux (5 Mo maximum).');
    final int? knownSize = file.lengthSync();
    if (knownSize != null && knownSize > maxImportBytes) {
      throw tooLarge;
    }
    // Lecture par morceaux : on ne garde jamais plus de 5 Mo en mémoire.
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final Uint8List chunk in file.readAsByteStream()) {
      if (builder.length + chunk.length > maxImportBytes) {
        throw tooLarge;
      }
      builder.add(chunk);
    }
    final Uint8List bytes = builder.takeBytes();
    final String text = utf8.decode(bytes, allowMalformed: true);
    return decodeText(text);
  }

  /// Texte lisible (plan + courses) suivi d'un code compact réutilisable.
  static String encodeText(AppData data) {
    final DateTime week = startOfWeek(DateTime.now());
    final String plan = weekPlanAsText(data, week);
    final String list = shoppingListAsText(data, week);
    final Map<String, dynamic> full = data.toJson();
    final Map<String, dynamic> payload = <String, dynamic>{
      'dishes': full['dishes'],
      'plan': full['plan'],
      'extras': full['extras'],
      'checked': full['checked'],
      'removed': full['removed'],
    };
    final String code = base64Encode(utf8.encode(jsonEncode(payload)));
    return '$plan\n\n$list\n\n$_codeMarker$code';
  }

  /// Lit un texte copié (message, e-mail) ou le contenu d'un fichier.
  static AppData? decodeText(String text) {
    if (text.length > maxTextLength) {
      return null;
    }
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final int index = trimmed.lastIndexOf(_codeMarker);
    if (index >= 0) {
      final String code = trimmed.substring(index + _codeMarker.length).trim();
      try {
        final dynamic decoded = jsonDecode(utf8.decode(base64Decode(code)));
        if (decoded is Map<String, dynamic>) {
          return AppData.fromJson(decoded);
        }
      } catch (_) {
        return null;
      }
    }
    try {
      final dynamic decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        return AppData.fromJson(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static String qrPayload(AppData data, DateTime weekStart) {
    return shoppingListAsText(data, weekStart);
  }
}
