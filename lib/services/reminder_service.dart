import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// État d'un rappel de courses.
enum ReminderState { disabled, scheduled, blocked, unsupported, error }

class ReminderStatus {
  ReminderStatus(this.state, [this.message]);

  final ReminderState state;
  final String? message;

  bool get isBlocked => state == ReminderState.blocked;
}

/// Rappels locaux : aucune connexion internet, tout est planifié sur l'appareil.
class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _notificationId = 4201;
  static const String _channelId = 'rappels_courses';

  static bool _initialized = false;

  static bool get supported => !kIsWeb;

  static bool get canOpenSettings {
    if (kIsWeb) {
      return false;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  /// Initialisation à la demande : les données de fuseaux horaires ne sont
  /// chargées que si un rappel est réellement programmé (économie de mémoire).
  static Future<void> init() async {
    if (!supported || _initialized) {
      return;
    }
    tzdata.initializeTimeZones();
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const LinuxInitializationSettings linux =
        LinuxInitializationSettings(defaultActionName: 'Ouvrir');
    const WindowsInitializationSettings windows =
        WindowsInitializationSettings(
      appName: 'Repas et courses',
      appUserModelId: 'com.repas.courses',
      guid: 'd8b5c4a2-7c1e-4f3b-9a6d-2e5f8b1c7a34',
    );
    const InitializationSettings settings = InitializationSettings(
      android: android,
      iOS: darwin,
      macOS: darwin,
      linux: linux,
      windows: windows,
    );
    try {
      await _plugin.initialize(settings: settings);
    } catch (_) {
      // Le système ne propose pas de notifications : l'écran Réglages
      // affiche le message correspondant.
    }
    _initialized = true;
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Rappels de courses',
      channelDescription: 'Rappel le jour des courses',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
    linux: LinuxNotificationDetails(),
  );

  /// Vérifie et demande l'autorisation si besoin.
  static Future<bool> ensurePermission() async {
    if (!supported) {
      return false;
    }
    try {
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final AndroidFlutterLocalNotificationsPlugin? android =
              _plugin.resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>();
          if (android == null) {
            return false;
          }
          final bool enabled = await android.areNotificationsEnabled() ?? false;
          if (enabled) {
            return true;
          }
          return await android.requestNotificationsPermission() ?? false;
        case TargetPlatform.iOS:
          final IOSFlutterLocalNotificationsPlugin? ios =
              _plugin.resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin>();
          return await ios?.requestPermissions(
                alert: true,
                badge: true,
                sound: true,
              ) ??
              false;
        case TargetPlatform.macOS:
          final MacOSFlutterLocalNotificationsPlugin? macos =
              _plugin.resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin>();
          return await macos?.requestPermissions(
                alert: true,
                badge: true,
                sound: true,
              ) ??
              false;
        default:
          return true;
      }
    } catch (_) {
      return false;
    }
  }

  /// Planifie un rappel chaque semaine, au jour et à l'heure choisis.
  static Future<ReminderStatus> scheduleWeekly({
    required int weekday,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!supported) {
      return ReminderStatus(
        ReminderState.unsupported,
        'Les rappels ne fonctionnent pas dans le navigateur.',
      );
    }
    await init();
    final bool allowed = await ensurePermission();
    if (!allowed) {
      return ReminderStatus(
        ReminderState.blocked,
        'Les notifications sont bloquées. Autorise-les pour recevoir le rappel.',
      );
    }
    try {
      final DateTime now = DateTime.now();
      int daysAhead = (weekday - now.weekday) % 7;
      if (daysAhead < 0) {
        daysAhead += 7;
      }
      DateTime next = DateTime(now.year, now.month, now.day, hour, minute)
          .add(Duration(days: daysAhead));
      if (!next.isAfter(now)) {
        next = next.add(const Duration(days: 7));
      }
      // tz.local vaut UTC tant qu'aucun fuseau système n'est chargé : on
      // convertit l'heure locale de l'appareil en UTC pour que le rappel
      // tombe à la bonne heure.
      await _plugin.zonedSchedule(
        id: _notificationId,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(next.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      return ReminderStatus(ReminderState.scheduled);
    } catch (error) {
      return ReminderStatus(
        ReminderState.error,
        'Le rappel n\'a pas pu être programmé sur ce système.',
      );
    }
  }

  static Future<void> cancel() async {
    if (!supported || !_initialized) {
      return;
    }
    try {
      await _plugin.cancel(id: _notificationId);
    } catch (_) {
      // Rien à annuler.
    }
  }

  static Future<void> openSystemSettings() async {
    if (!supported) {
      return;
    }
    await init();
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.openAppNotificationSettings();
      }
    } catch (_) {
      // L'utilisateur peut ouvrir les réglages du système lui-même.
    }
  }
}
