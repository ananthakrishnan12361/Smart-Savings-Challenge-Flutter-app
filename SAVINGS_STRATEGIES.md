# SAVINGS_STRATEGIES.md

The strategy engine lives in `lib/domain/strategies/`. It is **pure Dart**: no Flutter, no database, no clock, no unseeded randomness. The same input always gives the same plan, so every strategy is unit-tested (`test/domain/strategies_test.dart`).

## How it works
```
StrategyRequest (currency, params, startDate, endDate, target)
        │  SavingsStrategy.generate()
        ▼
StrategyPlan (items[], warnings[], total, count, isBoard)
```
- `PlanItem` = sequence, amount, optional `dueDate`. Board boxes have no date; scheduled strategies always do.
- Parameters are stored as JSON in `Challenges.config`. Money params end in `Minor` (integer minor units).
- Bad input throws `StrategyConfigException` with a message that is safe to show to the user.
- **Adding a strategy:** implement `SavingsStrategy`, register it in `StrategyRegistry.defaults()`. No other file changes.
- Plans are capped at 5,000 items so a typo cannot freeze the app.

## Strategies
| Type | Params | Notes |
|---|---|---|
| `numberBoard` | `algorithm`, `minMinor`, `maxMinor`, `incrementMinor`, `boxCount`, `roundToMinor`, `shuffleSeed` + request `target` | **Total always equals the target exactly** (see below) |
| `fixedDaily` | `amountMinor` | One item per day, leap years counted |
| `progressiveDaily` | `startAmountMinor`, `incrementMinor`, `durationDays` or end date, `adjustLastToTarget` | Day n = start + (n−1)·increment. Warns if the total misses the target |
| `weekly` | `weekdays` (1=Mon..7=Sun), `amountMinor` | Any combination of weekdays |
| `monthly` | `dayOfMonth` (1–31), `amountMinor` | 31st becomes 28/29 Feb, 30 Apr, etc. |
| `fiftyTwoWeek` | `baseMinor`, `weeks` (52), `reverse` | Week n = n × base. Total 1,378 × base |
| `custom` | `rules[]`: `weekdays`, `monthDays`, `everyNDays`, `oneOff` | Rules combine; items sorted by date |

## Number board: guaranteeing the target
Example: ₹20, ₹40 … ₹2,000 adds up to **₹1,01,000**, not ₹1,00,000. Algorithms:

- **linear**: builds min, min+inc, … up to max (or box count), then fits to the target:
  1. Over target: reduce the last box (20 … 1980 stay, 2000 becomes **1,000**). If the last box would fall below the minimum, drop it and give the leftover to the previous box.
  2. Under target: grow the last box (up to max if set); otherwise append extra boxes. A remainder below the minimum is merged into the previous box.
- **equalSplit**: `boxCount` equal boxes; the remainder is spread one currency unit at a time over the last boxes.
- **ascendingFit**: `boxCount` boxes with a computed increment so the sum lands on the target; the leftover is spread over the largest boxes, so the order stays ascending.
- `shuffleSeed` shuffles box order deterministically without changing the total.
- A final check throws if the sum ever differs from the target. The database layer re-checks it when a board is saved.

## Not in the engine (by design)
- Dates are local calendar dates (date-only `DateTime`). Day arithmetic uses `DateTime(y, m, d + n)`, so DST cannot shift a date.
- Streaks, reminders and analytics consume plans but live in their own modules.
