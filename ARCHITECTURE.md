# ARCHITECTURE.md

Offline-first Flutter app, clean architecture. Business rules never import Flutter or the database.

```
lib/
  core/            money, theme, widgets, providers, database (Drift), utils
  domain/          entities, repository interfaces, strategies, engines, services, usecases   <- pure Dart
  data/            repository implementations (Drift)
  features/        dashboard, challenges, savings_boards, transactions, analytics, settings (UI + view models)
  routing/         GoRouter + bottom-navigation shell
```

## Layers and rules
| Layer | May import | Notes |
|---|---|---|
| `domain/strategies`, `domain/engines` | Dart only (+ equatable, core/money, core/utils) | Deterministic, unit-tested. Strategy, streak, prediction and stats logic live here |
| `domain/usecases`, `domain/services` | domain + repository **interfaces** | Orchestration: create challenge, record savings, overview |
| `data/` | domain + Drift | Only place that knows SQL |
| `features/*` | everything above via Riverpod providers | Widgets contain no business rules |

## Key decisions
- **Money:** integer minor units + currency (`core/money`). Multi-currency; Indian grouping for INR.
- **Dates:** date-only values; stored as `yyyy-MM-dd` so timezone changes cannot move a contribution to another day.
- **Append-only ledger:** corrections and reversals are new rows. Saved totals are derived. See DATABASE_SCHEMA.md.
- **Plans are never stored.** A challenge stores its strategy parameters (`config.params`); the plan, streak slots and predictions are recomputed deterministically. Board boxes are stored because they are user-visible state.
- **Pluggable strategies:** implement `SavingsStrategy`, register in `StrategyRegistry`. Nothing else changes.
- **Streaks follow the schedule, not app opens.** See below.
- **State:** Riverpod. `overviewsProvider` recomputes every challenge's progress when challenges, ledger or board boxes change (Drift table updates).
- **Navigation:** GoRouter. Tabs live in a `StatefulShellRoute`; create, detail and history are full-screen routes.
- **Testing seams:** `clockProvider` for "now", `appDatabaseProvider` for an in-memory DB.

## Streak rules (`domain/engines/streak_engine.dart`)
- A **slot** is a window needing one contribution: an exact date (daily/weekly/monthly/custom plans) or a calendar period (week/month) for number boards.
- A slot is **met** if the day has a positive *net* confirmed amount (reversals cancel). Several contributions in one slot count once.
- A slot that is still open today and unmet is **pending**: it neither breaks the streak nor counts as missed.
- Past unmet slots are **missed** and reset the current streak. Future slots are ignored.
- Slots inside a **pause** are skipped (`config.pauses`).
- Outputs: current streak, longest streak, history of runs, missed slots, on-schedule %, and **weekly consistency** (weeks where every slot was met), which is reported separately from the streak.
- Milestones: 3, 7, 14, 30, 50, 100, 365.

## Planned (see TRACKER.md)
Notifications adapter (phase 6), analytics (7), achievements (8), backup/transfer/billing adapters (9), ads module (10).
