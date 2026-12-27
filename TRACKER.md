# TRACKER.md — Smart Savings Challenge (master task tracker)

> **Resume rule:** if a session stops, open this file, find the first task that is `[ ]` or `[~]`, and continue from there.
> **Update rule:** whenever code, config or docs change, update the affected task's status, the *Changelog* and the *Resume point* in the same commit.
> Legend: `[x]` done · `[~]` in progress · `[ ]` todo · `[!]` blocked

## Resume point
- **Last updated:** 2026-12-27
- **Currently on:** Phases 1-11 done in code; UI redesign done for all pages. Remaining work needs the user or accounts: physical-device run (11.4), Play Store listing/assets (11.5), Google Drive OAuth credentials, Play Console product for Premium (price shown: ₹49, set in `lib/core/constants/premium_pricing.dart`). Leftovers: 1.11, 1.12, 3.2, 3.5.
- **Checks at last update:** `flutter analyze` clean, 182 tests pass (incl. UI smoke test at phone size, 1.4x text).
- **Tooling gotchas (Windows Smart App Control):** codegen with `dart run build_runner build --force-jit`; Windows tests use system `winsqlite3` (pubspec `hooks`); release APK/web builds only work on GitHub Actions (local gen_snapshot/font-subset are blocked); debug APK works locally.
- **Test gotchas:** widget tests must run DB work through `dbOp()` and call `shutDown()`; override `notificationGatewayProvider` and `fileGatewayProvider`; `scrollUntilVisible` stops once an item is built, so also call `ensureVisible` before tapping; use `BackupCrypto(iterations: 2000)` in tests.
- **Demo/APK:** demo flavor seeds sample data (`lib/main_demo.dart`); GitHub Actions uploads artifact `apks` per push.
- **Ads:** disabled; premium state `unknown` also means no ads.
- **Known limits:** dashboard totals/analytics use only the default currency; backups are replace-all; remote `origin` = github.com/ananthakrishnan12361/Smart-Savings-Challenge-Flutter-app.
- **Blockers:** none.

## Decisions (fixed)
| Topic | Decision | Why |
|---|---|---|
| App / package | `smart_savings_challenge`, org `com.savingschallenge` | Personal project, no company id |
| Currency | Multi-currency; default INR with Indian grouping (₹1,00,000) | Requested |
| Money | Integer minor units (paise/cents) + currency code per amount | No float errors |
| DB | Drift/SQLite, built to avoid future schema churn: JSON `config`/`extra` columns, key-value `app_settings` table, append-only transaction ledger, `schemaVersion` + migration framework from day 1 | New strategies/features need no table changes |
| Privacy | No backend, no personal financial data on servers; backend only on explicit opt-in | Requested |
| Free tier | Local use + manual import/export | Requested |
| Premium | Encrypted backup/restore to user's own Google Drive (user-visible file, explicit permission), via store billing (Play Billing / IAP) | Requested |
| Transfer | QR holds pairing info only (host, port, one-time key, fingerprint); encrypted DB goes over the local network | Requested |
| Ads | Full architecture, **disabled** (`AdsConfig` all false), no-op provider, premium = never ads | Requested |
| Architecture | Clean Architecture; engines (strategy, streak, scheduler) are pure Dart with no Flutter imports; adapters for backup/transfer/ads/billing | Extensible |

## Environment (Phase 1)
| # | Task | Status | Notes |
|---|---|---|---|
| 1.1 | Inspect system | [x] | No Flutter, no Android SDK, JDK 25 only |
| 1.2 | Flutter SDK 3.50.4 / Dart 3.14.4 → `C:\src\flutter` | [x] | On user PATH |
| 1.3 | JDK 17 (Temurin) | [x] | Used via `flutter config --jdk-dir`; JDK 25 left as is |
| 1.4 | Android cmdline-tools + platform-tools, platforms 35 and 36, build-tools 35.0.0 and 28.0.3 | [x] | `%LOCALAPPDATA%\Android\Sdk`, `ANDROID_HOME` set |
| 1.5 | Licenses accepted | [x] | |
| 1.6 | `flutter doctor` clean | [x] | No issues found |
| 1.7 | Create project (android, web, windows) | [x] | `flutter create .` |
| 1.8 | Add dependencies | [x] | See list below |
| 1.9 | Enable Windows Developer Mode | [x] | Done by user |
| 1.10 | Run sample app (`flutter run -d chrome`) | [x] | Debug run works. Release web build is blocked by Smart App Control (unsigned `font-subset.exe`). Workaround: `flutter build web --no-tree-shake-icons` or turn Smart App Control off (it can't be turned back on). |
| 1.11 | VS Code Dart + Flutter extensions | [ ] | Not detected; install from the Extensions panel |
| 1.12 | Physical Android device guide | [ ] | Goes into DEVELOPMENT_SETUP.md |

### Dependencies installed
Runtime: flutter_riverpod, go_router, drift, drift_flutter, sqlite3_flutter_libs, path_provider, path, fl_chart, flutter_local_notifications, timezone, flutter_timezone, shared_preferences, flutter_secure_storage, intl, uuid, collection, equatable, crypto, cryptography, qr_flutter, mobile_scanner.
Dev: drift_dev, build_runner, flutter_lints, mocktail.
To add later (when the phase needs them): google_sign_in + googleapis (Drive), in_app_purchase (billing), file_picker + share_plus (import/export), google_mobile_ads (only when ads are enabled).

## Phase 2 — UI foundation
| # | Task | Status |
|---|---|---|
| 2.1 | Folder structure (core, features, data, domain, routing) | [x] | `data/` and `domain/` folders are created in Phase 3 when first used |
| 2.2 | Design system: Material 3 light and dark themes, gradients, spacing and typography tokens | [x] | `core/theme/`, `core/constants/app_spacing.dart` |
| 2.3 | Reusable widgets: cards, animated number, circular progress, empty/error/loading states | [x] | `core/widgets/`: AnimatedMoneyText, ProgressRing, StatChip, SectionHeader, EmptyState/Loading/Error, ResponsiveBody |
| 2.4 | GoRouter + bottom navigation (Home, Challenges, Board, Analytics, Settings) | [x] | `routing/`, StatefulShellRoute keeps each tab's state |
| 2.5 | Money formatter (multi-currency, Indian grouping) | [x] | `core/money/`, 5 unit tests |
| 2.6 | Dashboard (mock data, UI development only) | [x] | Mock lives only in `features/dashboard/application/dashboard_providers.dart`; replaced in Phase 5 |

## Phase 3 — Database (Drift)
| # | Task | Status |
|---|---|---|
| 3.1 | Tables: challenges, schedules, transactions (ledger), boards, board_items, streaks, achievements, notifications_log, app_settings, entitlements | [x] | `core/database/tables.dart`; design rules in DATABASE_SCHEMA.md |
| 3.2 | Migration framework + schema export + migration tests | [~] | `schemaVersion=1`, `_upgrade` hook, `drift_schemas/` snapshot done. Migration tests start when v2 exists |
| 3.3 | Repository interfaces (domain) and implementations (data) | [x] | Challenge, Ledger, Board, Settings done. Streak, Achievement, Notification, Entitlement repos arrive with their phases (tables exist) |
| 3.4 | CRUD tests | [x] | 17 DB tests: CRUD, reversal/correction, duplicate-box prevention, cascade, FK, dedupe key, settings |
| 3.5 | Optional encryption at rest (SQLCipher) behind a flag | [ ] | Via sqlite3 hook `source: sqlcipher`; decide with Phase 9 backup work |
| 3.6 | Web assets `sqlite3.wasm` + `drift_worker.js` in `web/` so the DB runs in Chrome | [x] | `web/sqlite3.wasm` + `web/drift_worker.js` from drift-2.36.0 release (must match the drift version when upgrading) |
| 3.7 | Riverpod providers for DB and repositories | [x] | `core/database/database_providers.dart` |

## Phase 4 — Savings Strategy Engine (pure Dart)
| # | Task | Status |
|---|---|---|
| 4.1 | `SavingsStrategy` interface and registry | [x] | `domain/strategies/strategy.dart`, `strategy_registry.dart` |
| 4.2 | Number board generator (auto-adjust the last box so the sum equals the target; ₹20..₹2000 sums to 1,01,000, so the last box is trimmed) | [x] | 3 algorithms + seeded shuffle; total always exact |
| 4.3 | Fixed daily, weekly (chosen weekdays), monthly (clamped day-of-month) | [x] | `scheduled_strategies.dart` |
| 4.4 | Progressive daily, 52-week, custom schedule | [x] | `scheduled_strategies.dart` |
| 4.5 | Unit tests (sum validation, leap years, month lengths) | [x] | 24 tests in `test/domain/strategies_test.dart` |

## Phase 5 — Transactions, streaks, MVP screens
| # | Task | Status |
|---|---|---|
| 5.1 | Challenge create/edit/pause/resume/delete flow | [x] | Create (live preview from the real engine), detail, pause/resume/cancel, edit, delete with explained keep-history vs delete-everything |
| 5.2 | Interactive savings board (confirm dialog, no duplicate completion, multi-select, custom amount) | [x] | `features/savings_boards`: states pending/selected/completed/overdue, multi-select, review dialog, explicit confirm; duplicates blocked at DB level |
| 5.3 | Transaction recording, reversal and correction (ledger, nothing is edited in place) | [x] | Ledger reverse/correct in History screen; offsetting entries, original kept |
| 5.4 | Savings vs Investment categories (manual entries only, no claim of real transfers) | [x] | Savings/Investment per challenge and per entry; disclaimer shown; no real transfers claimed |
| 5.5 | Streak engine (schedule-based) and separate weekly consistency | [x] | `domain/engines/streak_engine.dart`; weekly consistency reported separately |
| 5.6 | Missed-contribution calculation | [x] | Missed slots from the same engine; shown on cards, detail and dashboard |
| 5.7 | Goal completion prediction | [x] | `goal_prediction.dart`: schedule-based, falls back to pace; shows behind-schedule amount |
| 5.8 | Tests | [x] | 83 tests: engines (streak, prediction, stats), services against a real DB, and 4 UI flows (empty states, create via form with live preview, board box confirm, dashboard totals) |

## Phase 6 — Notifications
| # | Task | Status |
|---|---|---|
| 6.1 | Scheduler (pure Dart) producing reminders from schedules | [x] | `domain/notifications/reminder_planner.dart` pure planner (reminders, next-morning missed notice, milestone/completion events); 13 unit tests |
| 6.2 | flutter_local_notifications adapter, timezone aware, Android 13+ permission | [x] | `NotificationGateway` + `LocalNotificationGateway` (inexact scheduling, timezone-aware, Android 13 permission, boot receiver, desugaring); no-op on web/desktop. Real-device delivery not yet verified (needs phone/emulator) |
| 6.3 | Missed-contribution notice with duplicate prevention + history page | [x] | `notification_logs` table via `NotificationLogRepository` (insertIfAbsent by dedupeKey); history page `/notifications` with bell + unread badge on dashboard |
| 6.4 | Reschedule on app start, edit, pause | [x] | `NotificationService.reconcile()` runs at start, on resume, and on every data change (confirm/edit/pause/delete); settings section for time, weekdays, toggles, test notification |

## Phase 7 — Analytics
| # | Task | Status |
|---|---|---|
| 7.1 | Animated fl_chart graphs (daily, weekly, monthly, progress, target vs actual) | [x] | `domain/engines/analytics_engine.dart` (pure) + fl_chart animated stacked bars (day/week/month auto), progress-vs-plan lines, donuts with tooltips; verified in Chrome |
| 7.2 | Date filters | [x] | Filters 7d/30d/3m/6m/1y/custom date range; ranges clamp to today |
| 7.3 | Strategy-wise and savings-vs-investment charts | [x] | Strategy distribution, savings-vs-investment, consistency (met %, perfect weeks, streaks); single currency, others excluded with a note |

## Phase 8 — Gamification
| # | Task | Status |
|---|---|---|
| 8.1 | Achievement engine and badges | [x] | `achievement_engine.dart` (17 badges incl. every streak milestone, defined in code), `AchievementService` + `achievements` table (unlock persists; reversals never revoke); badges page with progress; toast on unlock; 11 tests |
| 8.2 | Milestone animations | [x] | Confetti burst on milestone/completion dialog (`core/widgets/confetti.dart`), animated badge progress bar, unlock snackbar |

## Phase 9 — Backup, transfer, premium
| # | Task | Status |
|---|---|---|
| 9.1 | `BackupAdapter` interface; local file export/import (free) | [x] | `BackupRepository`/`BackupService` + `FileGateway` (file_picker); `.ssbackup` JSON, atomic replace-all restore, preview + explicit confirm; premium never exported |
| 9.2 | Encryption (AES-GCM, key derived from user passphrase) | [x] | `BackupCrypto` AES-256-GCM + PBKDF2-SHA256 200k, authenticated header; tamper/wrong-passphrase tests |
| 9.3 | Google Drive adapter (premium, explicit consent, user-visible file) | [~] | `CloudBackupAdapter` + premium-gated `CloudBackupService` (encrypted bytes only) done and tested with a fake; **Google Drive itself needs OAuth credentials** (steps in PREMIUM_FEATURES.md); `UnconfiguredCloudAdapter` shown meanwhile |
| 9.4 | iCloud adapter (optional, later) | [~] | iCloud deferred: same adapter interface; no iOS project yet |
| 9.5 | QR pairing + LAN transfer adapter (QR = pairing info only) | [x] | `TransferPairing` (QR = pairing info only), `LanTransferServer/Client` (one-shot, token + one-time key, LAN-only hosts), send/receive screens; tested on loopback; **two-phone test pending** |
| 9.6 | `EntitlementService` abstraction + Play Billing/IAP adapters + restore purchases | [~] | `EntitlementService` + repository + `PurchaseGateway` + restore + Premium screen done and tested; **Play Billing adapter needs a Play Console product**; `NoStorePurchaseGateway` in use |

## Phase 10 — Ads (architecture only, disabled)
| # | Task | Status |
|---|---|---|
| 10.1 | `AdsConfig` (all flags false), `AdProvider` interface, `NoopAdProvider` | [x] | `lib/ads/ads_config.dart` (all flags false), `AdProvider`, `NoopAdProvider`; no ad SDK dependency in pubspec |
| 10.2 | `AdEligibilityService`, `AdFrequencyController`, `AdManager` | [x] | `AdEligibilityService`, `AdFrequencyController` (+ persisted `AdState`), `AdManager` (lazy init, failures swallowed) |
| 10.3 | Banner container widget; placement rules (never on the board or confirm screens) | [x] | `BannerAdSlot` (zero size unless eligible) on dashboard, analytics, history; `AdPolicy` blocks board/confirm/entry/premium screens |
| 10.4 | App-open eligibility and frequency cap | [x] | App-open hook on resume: 4h interval, 3/day, 3-day grace, backoff |
| 10.5 | AdMob provider stub (not initialised), alternative provider stub | [x] | `AdMobAdProvider` and `AlternativeAdProvider` stubs: no SDK, never initialise, no keys |
| 10.6 | Unit tests (premium never sees ads, disabled never initialises, caps, failures) | [x] | 27 tests: disabled never initialises, premium/unknown never sees ads, consent, blocked screens, caps, failures |
| 10.7 | Provider comparison in AD_MONETIZATION.md | [x] | AD_MONETIZATION.md incl. provider comparison and enable-later checklist |

## Phase 11 — Final testing and release
| # | Task | Status | Notes |
|---|---|---|---|
| 11.1 | Offline and persistence tests | [x] | `test/edge_cases_test.dart`: restart on a real file DB, no networking imports outside LAN transfer |
| 11.2 | Edge cases (timezone, leap year, restart) | [x] | Feb 29 clamp, DST, week boundaries, money |
| 11.3 | Responsive UI checks | [x] | `test/ui_smoke_test.dart`: every page with demo data at 360x640, text 1.0x and 1.4x, fails on any overflow |
| 11.4 | Physical Android device run | [ ] | Needs the user: install demo APK from GitHub Actions artifact `apks` |
| 11.5 | Play Store prep (signing, privacy policy, data safety form) | [~] | Docs and key.properties signing done; store listing/assets/account are manual (PLAY_STORE_PREP.md) |
| 11.6 | Demo flavor with sample data + APK pipeline | [x] | `lib/main_demo.dart`, flavors prod/demo, `.github/workflows/build-apk.yml` (release APKs built on GitHub; local release build is blocked by Smart App Control) |

## UI redesign (modern look)
| # | Page | Status | Notes |
|---|---|---|---|
| R.1 | Dashboard | [x] | Whole-rupee hero, today progress + Add, stat strip, grouped lists |
| R.2 | Challenges list | [x] | Ring cards, filter chips, next-due / streak / missed pills |
| R.3 | Challenge detail | [x] | Hero with finish date, stat strip, sticky Add/Board bar |
| R.4 | Savings board | [x] | Compact hero, legend, floating selection bar |
| R.5 | Analytics | [x] | Range hero, stat strips, compact donut legend |
| R.6 | Profile and settings | [x] | Header card, grouped sections |
| R.7 | Backup and transfer | [x] | Grouped cards, Free/Premium pills |
| R.8 | Transaction history | [x] | Hero + stat strip, entries grouped by month (was a fixed-ratio grid that overflowed on phones) |
| R.9 | Premium | [x] | Hero with price from `PremiumPricing` (₹49, editable in one place) |
| R.10 | Achievements, Notifications | [x] | Progress hero, Earned / In progress sections, icon badges |
| R.11 | Empty/error states | [x] | Scrollable so large text never overflows |
| R.12 | Create challenge form | [x] | Sections (Basics, Strategy tiles, Plan), side-by-side date tiles, gradient preview, sticky Create button; input labels now sit inside filled fields app-wide |
| R.13 | Board auto-fill, pending cap, withdrawals | [x] | Free amounts fill board boxes in order (even future ones) with a fill animation + encouraging text; leftover shows as partial progress on the next box; Add savings accepts only the pending amount (with Fill remaining chip); "I used some savings" withdrawal reopens boxes and reactivates a completed challenge |
| R.14 | Savings board on scheduled challenges | [x] | Weekly/monthly/daily/52-week challenge pages show a board of planned instalments filled in order by what you saved (future boxes fill with extra savings, leftover shown as partial fill) |

## Documentation
| File | Status |
|---|---|
| TRACKER.md | [x] created |
| README.md | [x] |
| DEVELOPMENT_SETUP.md | [x] |
| ARCHITECTURE.md | [x] |
| DATABASE_SCHEMA.md | [x] |
| SAVINGS_STRATEGIES.md | [x] |
| NOTIFICATION_LOGIC.md | [x] |
| PREMIUM_FEATURES.md | [x] |
| AD_MONETIZATION.md | [x] |
| DEVELOPMENT_PROGRESS.md | [x] |

## Changelog
- 2026-12-26 — Environment installed; project created; dependencies added; tracker created.
- 2026-12-26 — Developer Mode enabled; sample app runs in Chrome (debug); analyze and test pass.

- 2026-12-26 — Phase 2: theme, money, widgets, router + shell, mock dashboard, tests.
- 2026-12-26 — Phase 3: Drift schema v1, domain entities, 4 repositories, providers, 17 DB tests, schema snapshot, DATABASE_SCHEMA.md.
- 2026-12-27 — Phase 4: strategy engine (7 strategies, registry), SAVINGS_STRATEGIES.md, 24 tests. Repaired TRACKER.md encoding.
- 2026-12-27 — Phase 5: streak/prediction/stats engines, challenge+savings services, full MVP screens (create, list, detail, board, history, dashboard, settings), 83 tests, ARCHITECTURE.md.
- 2026-12-27 — Phase 6: reminder planner, notification gateway/service/log, history page, settings, Android config, 19 new tests (102 total).
- 2026-12-27 — Phase 7: analytics engine, charts, filters, analytics screen, NOTIFICATION_LOGIC.md; 111 tests.
- 2026-12-27 — Phase 8: achievement engine/service/badges page, unlock toast, confetti celebration.
- 2026-12-27 — Phase 9: encrypted local backup/restore, LAN+QR phone transfer, entitlement + cloud adapter abstractions, Backup and Premium screens, PREMIUM_FEATURES.md.
- 2026-12-27 — Phase 10: ads architecture (disabled): config, provider interface + stubs, eligibility, frequency, manager, banner slot, 27 tests, AD_MONETIZATION.md.
- 2026-12-27 — Phase 11: demo flavor, edge-case tests, release docs, GitHub Actions APK build.
- 2026-12-27 — UI redesign of all main pages; Premium shows ₹49; history page fixed for phones; UI smoke test (360x640, 1.4x text); empty states scroll; 182 tests.
