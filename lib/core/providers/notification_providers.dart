import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/notifications/gateway_factory.dart';
import '../../data/repositories/notification_log_repository_impl.dart';
import '../../domain/entities/notification.dart';
import '../../domain/notifications/notification_gateway.dart';
import '../../domain/repositories/notification_log_repository.dart';
import '../../domain/usecases/notification_service.dart';
import '../database/database_providers.dart';
import 'app_providers.dart';

final notificationGatewayProvider = Provider<NotificationGateway>(
  (_) => createNotificationGateway(),
);

final notificationLogRepositoryProvider = Provider<NotificationLogRepository>(
  (ref) => DriftNotificationLogRepository(ref.watch(appDatabaseProvider)),
);

final notificationServiceProvider = Provider(
  (ref) => NotificationService(
    overviews: ref.watch(overviewUseCaseProvider),
    planner: ref.watch(plannerProvider),
    logs: ref.watch(notificationLogRepositoryProvider),
    settings: ref.watch(settingsRepositoryProvider),
    gateway: ref.watch(notificationGatewayProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Notification settings, persisted in the key-value settings table.
class NotificationPrefsNotifier extends Notifier<NotificationPrefs> {
  @override
  NotificationPrefs build() {
    ref
        .read(notificationServiceProvider)
        .loadPrefs()
        .then((p) {
          if (ref.mounted) state = p;
        })
        .catchError((_) {});
    return const NotificationPrefs();
  }

  Future<void> update(
    NotificationPrefs Function(NotificationPrefs) change,
  ) async {
    final service = ref.read(notificationServiceProvider);
    final wasEnabled = state.enabled;
    state = change(state);
    await service.savePrefs(state);
    if (state.enabled && !wasEnabled) await service.requestPermission();
    await service.reconcile();
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsNotifier, NotificationPrefs>(
      NotificationPrefsNotifier.new,
    );

final notificationLogProvider = StreamProvider<List<NotificationLog>>(
  (ref) => ref.watch(notificationLogRepositoryProvider).watchAll(),
);

final unreadNotificationsProvider = StreamProvider<int>(
  (ref) => ref.watch(notificationLogRepositoryProvider).watchUnreadCount(),
);

/// Watch once near the root: re-plans notifications whenever challenges or
/// contributions change, and once at start-up.
final notificationSyncProvider = Provider<void>((ref) {
  final service = ref.watch(notificationServiceProvider);
  service.gateway.init().then((_) => service.reconcile());
  ref.listen(overviewsProvider, (_, next) {
    if (next.hasValue) service.reconcile();
  });
});
