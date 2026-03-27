import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tzdata;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
  FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    tzdata.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iOS = DarwinInitializationSettings();

    const settings = InitializationSettings(android: android, iOS: iOS);

    await _notificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // handle taps
      },
    );
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'reminder_channel',
      'Reminders',
      channelDescription: 'Health reminders',
      importance: Importance.max,
      priority: Priority.high,
    );

    const iOSDetails = DarwinNotificationDetails();

    const platform =
    NotificationDetails(android: androidDetails, iOS: iOSDetails);

    await _notificationsPlugin.show(id, title, body, platform);
  }

  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
  }) async {
    final tzDate = tz.TZDateTime.from(scheduledDate, tz.local);

    const androidDetails = AndroidNotificationDetails(
      'reminder_channel',
      'Reminders',
      channelDescription: 'Health reminders',
      importance: Importance.max,
      priority: Priority.high,
    );

    const iOSDetails = DarwinNotificationDetails();

    const platform =
    NotificationDetails(android: androidDetails, iOS: iOSDetails);

    try {
      debugPrint('NotificationService: scheduling id=$id at $tzDate');
      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzDate,
        platform,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        // matchDateTimeComponents can be provided for repeating schedules; omitted here
      );
      debugPrint('NotificationService: scheduled id=$id');
    } catch (e, st) {
      debugPrint('NotificationService: failed to schedule id=$id -> $e\n$st');
      rethrow;
    }
  }

  static Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }
}
