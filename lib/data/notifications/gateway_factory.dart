import 'package:flutter/foundation.dart';

import '../../domain/notifications/notification_gateway.dart';
import 'local_notification_gateway.dart';

/// Android and iOS get real local notifications; everything else (web,
/// desktop) gets a no-op so the app behaves identically without them.
NotificationGateway createNotificationGateway() {
  if (kIsWeb) return const NoopNotificationGateway();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => LocalNotificationGateway(),
    _ => const NoopNotificationGateway(),
  };
}
