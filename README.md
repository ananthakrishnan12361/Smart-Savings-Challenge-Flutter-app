# Smart Savings Challenge

An offline-first, gamified savings and investment **tracker** for Android (Flutter). Pick a challenge, see your plan, tick off each contribution once you have really set the money aside, and watch streaks, graphs and badges grow.

> It is a tracking tool. It never moves money, connects to a bank, or invests for you. Entries are what *you* tell it you saved or invested.

## Features
* **Strategies:** number board (e.g. 100 boxes that sum exactly to ₹1,00,000), progressive daily, fixed daily, weekly (chosen weekdays), monthly (clamps to month end), 52-week, custom rules.
* **Interactive savings board:** pending / completed / overdue / selected, multi-select, explicit confirmation, no duplicate completion.
* **Ledger:** append-only; mistakes are undone by reversal or correction, never edited away. Savings and investment tracked separately.
* **Streaks** from the schedule (not app opens); milestones 3/7/14/30/50/100/365; weekly consistency reported separately.
* **Smart local reminders** + missed-contribution notices, notification history.
* **Analytics:** daily/weekly/monthly bars, progress vs plan, strategy split, savings vs investment, consistency; 7d–1y and custom ranges.
* **Achievements** (17 badges) and celebrations.
* **Multi-currency** (INR, USD, EUR, GBP, AED, JPY), dark and light themes.
* **Private by design:** no account, no backend, no analytics. Free local backup/restore (optionally AES-256 encrypted) and phone-to-phone transfer over Wi-Fi via QR.
* Premium (architecture ready, store not connected): ad-free + encrypted Google Drive backup. Ads are **disabled** and no ad SDK is included.

## Quick start
```bash
flutter pub get
flutter run -d chrome          # or an Android device/emulator
flutter test                   # 170+ tests
```
Build an APK for your phone (debug-signed, for personal install):
```bash
flutter build apk --release --flavor prod        # real app
flutter build apk --release --flavor demo -t lib/main_demo.dart   # same app with sample data
```
Full environment steps (Windows) are in [DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md).

## Architecture in one minute
Clean Architecture, feature-first UI: `domain/` (pure Dart: entities, strategies, engines, services), `data/` (Drift/SQLite repositories, backup, transfer), `features/` (screens + Riverpod), `core/` (theme, widgets, providers), `ads/` (disabled). Money is integer minor units; dates are `yyyy-MM-dd` keys; totals are derived from the append-only ledger.

| Doc | What |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | layers, data flow, decisions |
| [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) | tables, constraints, migration policy |
| [SAVINGS_STRATEGIES.md](SAVINGS_STRATEGIES.md) | every strategy and its rules |
| [NOTIFICATION_LOGIC.md](NOTIFICATION_LOGIC.md) | reminders, missed notices, dedupe |
| [PREMIUM_FEATURES.md](PREMIUM_FEATURES.md) | backup, transfer, entitlements |
| [AD_MONETIZATION.md](AD_MONETIZATION.md) | disabled ads architecture |
| [PLAY_STORE_PREP.md](PLAY_STORE_PREP.md) | release checklist, privacy policy draft, data safety |
| [DEVELOPMENT_PROGRESS.md](DEVELOPMENT_PROGRESS.md) / [TRACKER.md](TRACKER.md) | status and resumable task list |
