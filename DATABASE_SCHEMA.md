# DATABASE_SCHEMA.md

Local SQLite via Drift. Source of truth: [`lib/core/database/tables.dart`](lib/core/database/tables.dart).
Current `schemaVersion`: **1**. Snapshot: `drift_schemas/drift_schema_v1.json`.

## Design rules (why the schema should rarely change)
1. **Enums are TEXT** (`status`, `kind`, `strategyType`, ...). Adding a value needs no migration. Unknown values read back as a safe default.
2. **JSON columns** (`config`, `extra`, `rule`) hold strategy- and feature-specific data. A new strategy stores its parameters in `Challenges.config`.
3. **Key-value tables** (`app_settings`, `entitlements`, `achievements`) mean new settings, flags and badges are rows, not columns.
4. **Money is integer minor units** with a 3-letter currency code. No floats.
5. **Calendar dates are `yyyy-MM-dd` text.** A "Monday contribution" stays Monday if the device timezone changes. Instants (`createdAt`) are timestamps.
6. **Append-only ledger.** Reversals and corrections add rows. Nothing is edited in place, so history is auditable.
7. **Totals are derived** (`SUM` over the ledger), never stored twice, so they cannot drift out of sync.
8. **Integrity in the database**: foreign keys (`PRAGMA foreign_keys = ON`), CHECK constraints, and UNIQUE indexes that make bad states impossible.

## Tables
| Table | Purpose | Key constraints |
|---|---|---|
| `challenges` | A savings/investment goal | `targetMinor >= 0`; `deletedAt` = soft delete (history kept) |
| `contribution_schedules` | Reminder/contribution rule per challenge (JSON `rule`) | FK → challenges, cascade |
| `ledger_entries` | Every confirmed contribution, reversal and correction | FK → challenges, cascade; **UNIQUE(`reversesId`)** → an entry can be reversed once |
| `boards` | Savings board header | FK → challenges, cascade |
| `board_items` | Boxes of a board | UNIQUE(`boardId`,`sequence`); `amountMinor > 0`; **UNIQUE(`completedEntryId`)** → one entry completes at most one box |
| `streaks` | Cached streak numbers per challenge | PK = challengeId |
| `achievements` | Progress/unlock state; definitions live in code | PK = stable key |
| `notification_logs` | Notification history | **UNIQUE(`dedupeKey`)** → no duplicate missed-contribution notices |
| `app_settings` | Generic key → JSON value | PK = key |
| `entitlements` | Cached premium state (store is the source of truth) | PK = key |

## Ledger semantics
- `contribution`: positive amount.
- `reversal`: negative amount equal to the original, same date and kind, `reversesId` set. The box (if any) is reopened.
- `correction`: replacement contribution created together with a reversal of the wrong entry, in one transaction.
- Saved amount = `SUM(amountMinor)` of all entries for the challenge.
- One board box = one ledger entry. Completing several boxes creates several entries in one transaction.

## Deleting a challenge
- **Keep history** (`delete(id, keepHistory: true)`): sets `deletedAt`, disables schedules. It is hidden from lists, but its ledger still counts in analytics. New contributions are refused.
- **Delete everything** (`keepHistory: false`): removes the challenge and, by cascade, its schedules, ledger, boards, items and streak.

## Migrations
1. Bump `schemaVersion` in `app_database.dart`.
2. Add an `if (from < N) { ... }` step in `_upgrade` (never edit old steps).
3. `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas`
4. Add a migration test using the saved snapshots.

## Tooling notes (Windows)
- Code generation: `dart run build_runner build --force-jit`. `--force-jit` is needed because Windows Smart App Control blocks `gen_snapshot.exe`.
- Tests and Windows builds load the OS-provided signed `winsqlite3.dll` (see `hooks.user_defines` in `pubspec.yaml`). Other platforms use the bundled SQLite.
- Optional at-rest encryption (SQLCipher) is tracked as task 3.5. It can be enabled with a build flag without changing the schema.
