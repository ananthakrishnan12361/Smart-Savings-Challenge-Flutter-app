# Notification logic

All notifications are **local**: no push service, no server, no account. They only ask the user to record a contribution they made themselves; the app never claims money moved.

## Pieces
| Piece | File | Role |
|---|---|---|
| `ReminderPlanner` | `lib/domain/notifications/reminder_planner.dart` | Pure function: slots + done days + prefs + `now` → what should be scheduled / logged |
| `NotificationService.reconcile()` | `lib/domain/usecases/notification_service.dart` | Loads data, runs the planner, updates the OS schedule and the history |
| `NotificationGateway` | `lib/domain/notifications/notification_gateway.dart` | Interface to the OS. `LocalNotificationGateway` (Android/iOS), `NoopNotificationGateway` (web/desktop/tests) |
| `NotificationLogRepository` | `lib/data/repositories/notification_log_repository_impl.dart` | In-app history, unique `dedupeKey` |

## Rules
* **Reminder**: for every unmet slot, at the user's reminder time (default 20:00) on the slot's last day (and first day for multi-day slots such as weekly/monthly boards). Only on the chosen weekdays. Never on paused days.
* **Missed notice**: the morning after a slot closes with no contribution (default 09:00). Cancelled automatically if the user records it first, because the whole schedule is rebuilt from the database.
* **Milestone / completion**: one-off. Highest streak milestone reached (3/7/14/30/50/100/365) and goal completion, each shown once ever (`milestone:<id>:<n>`, `completed:<id>`).
* **No duplicates**: every notification has a `dedupeKey` (`reminder:<challenge>:<date>`, `missed:<challenge>:<slotEnd>`); the log has a UNIQUE index on it, and the OS id is a stable hash of it, so rescheduling replaces instead of duplicating.
* **Horizon**: 14 days ahead, max 50 pending alarms. The schedule is rebuilt on app start, on resume, and after any change to challenges or ledger (confirm, reverse, edit, pause, resume, delete).
* **History**: recent (3 days) reminders/missed notices whose time passed with the slot still unmet are written to the in-app history (bell on the dashboard). Reminders that fired but were satisfied later the same day are not reconstructed.
* **Timezone**: schedule times are local wall-clock; the plugin converts using the device timezone (`flutter_timezone`). Dates are `yyyy-MM-dd` keys, so travelling never shifts a due date.
* **Scheduling mode**: inexact (`inexactAllowWhileIdle`): no exact-alarm permission is needed; delivery can drift a few minutes in Doze.

## Android
`POST_NOTIFICATIONS` (requested at runtime on Android 13+, on first schedule or when the user enables reminders), `RECEIVE_BOOT_COMPLETED` + the plugin's boot receiver (reminders survive reboot), core library desugaring enabled in Gradle.

## Not yet verified
Real delivery on a physical device/emulator (tracker item). Everything up to the gateway is covered by tests (planner, service with a fake gateway, repository).
