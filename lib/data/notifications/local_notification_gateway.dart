import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/entities/notification.dart';
import '../../domain/notifications/notification_gateway.dart';

/// Real gateway for Android and iOS. Everything is local: no push service,
/// no server. Scheduling is inexact on purpose, so no special "exact alarm"
/// permission is required (reminders may drift by a few minutes in Doze).
class LocalNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'savings_reminders',
      'Savings reminders',
      channelDescription: 'Reminders and updates about your savings plans',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  bool get isSupported => true;

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (e) {
        debugPrint('Timezone lookup failed, falling back to UTC: $e');
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  @override
  Future<void> replaceScheduled(List<PlannedNotification> items) async {
    try {
      await init();
      if (!_ready) return;
      await _plugin.cancelAllPendingNotifications();
      for (final n in items) {
        await _plugin.zonedSchedule(
          id: n.platformId,
          title: n.title,
          body: n.body,
          scheduledDate: tz.TZDateTime.from(n.when, tz.local),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: n.challengeId,
        );
      }
    } catch (e) {
      debugPrint('Scheduling notifications failed: $e');
    }
  }

  @override
  Future<void> show(PlannedNotification n) async {
    try {
      await init();
      if (!_ready) return;
      await _plugin.show(
        id: n.platformId,
        title: n.title,
        body: n.body,
        notificationDetails: _details,
        payload: n.challengeId,
      );
    } catch (e) {
      debugPrint('Showing notification failed: $e');
    }
  }
}
