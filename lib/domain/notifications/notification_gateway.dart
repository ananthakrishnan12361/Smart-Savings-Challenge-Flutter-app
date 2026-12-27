import '../entities/notification.dart';

/// The only door to the operating system's notification features. The domain
/// and UI depend on this interface; the plugin lives behind it.
abstract interface class NotificationGateway {
  /// Whether this platform can deliver notifications at all.
  bool get isSupported;

  Future<void> init();

  /// Asks the user for permission if needed. Returns whether it is granted.
  Future<bool> requestPermission();

  /// Cancels every pending notification and schedules exactly [items].
  Future<void> replaceScheduled(List<PlannedNotification> items);

  /// Shows [n] immediately.
  Future<void> show(PlannedNotification n);
}

/// Used on web/desktop and in tests: accepts everything, does nothing.
class NoopNotificationGateway implements NotificationGateway {
  const NoopNotificationGateway();
  @override
  bool get isSupported => false;
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> replaceScheduled(List<PlannedNotification> items) async {}
  @override
  Future<void> show(PlannedNotification n) async {}
}
