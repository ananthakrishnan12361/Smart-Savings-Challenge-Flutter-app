import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/database/app_database.dart';
import 'package:smart_savings_challenge/core/database/database_providers.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/core/providers/app_providers.dart';
import 'package:smart_savings_challenge/core/providers/notification_providers.dart';
import 'package:smart_savings_challenge/domain/notifications/notification_gateway.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/usecases/challenge_service.dart';
import 'package:smart_savings_challenge/main.dart';

import 'data/test_helpers.dart';

/// Alternates real async work (SQLite) with fake-time pumps so database
/// futures, Drift stream timers and animations all get to complete.
Future<void> settle(WidgetTester t, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Runs a database operation in the same (fake-async) zone as the app's
/// providers, pumping until it finishes. Mixing zones deadlocks on the shared
/// database lock, so tests must never run DB work inside `runAsync` while the
/// app is mounted.
Future<T> dbOp<T>(WidgetTester t, Future<T> Function() op) async {
  var done = false;
  T? result;
  Object? error;
  op().then(
    (v) {
      result = v;
      done = true;
    },
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 400 && !done; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
  if (!done) throw StateError('database operation did not finish');
  if (error != null) throw error!;
  return result as T;
}

/// Unmounts the app so Drift can cancel its streams, then closes the database.
Future<void> shutDown(WidgetTester t, AppDatabase db) async {
  await t.pumpWidget(const SizedBox());
  await settle(t, rounds: 3);
  await t.runAsync(db.close);
}

Future<void> pumpApp(WidgetTester tester, AppDatabase db) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationGatewayProvider.overrideWithValue(
          const NoopNotificationGateway(),
        ),
        clockProvider.overrideWithValue(() => DateTime(2026, 3, 2, 10)),
      ],
      child: const SavingsApp(),
    ),
  );
  await settle(tester);
}

NewChallengeInput boardInput() => NewChallengeInput(
  title: 'Annual board',
  currency: Currency.inr,
  strategyType: StrategyType.numberBoard,
  params: {'minMinor': 2000, 'incrementMinor': 2000, 'maxMinor': 200000},
  startDate: DateTime(2026, 3, 1),
  target: Money.major(100000),
  frequency: Frequency.daily,
);

void main() {
  late AppDatabase db;
  setUp(() => db = memoryDb());

  testWidgets('empty app shows friendly empty states on every tab', (
    tester,
  ) async {
    await pumpApp(tester, db);
    expect(find.text('Start your first challenge'), findsOneWidget);

    await tester.tap(find.text('Challenges'));
    await settle(tester, rounds: 6);
    expect(find.text('No challenges yet'), findsOneWidget);

    await tester.tap(find.text('Board'));
    await settle(tester, rounds: 6);
    expect(find.text('No savings boards yet'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await settle(tester, rounds: 6);
    expect(find.text('Smart reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Your data stays on this device'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Your data stays on this device'), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets('create a board challenge from the form, with a live preview', (
    tester,
  ) async {
    await pumpApp(tester, db);
    await tester.tap(find.text('Create challenge'));
    await settle(tester, rounds: 6);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Challenge name'),
      'Annual board',
    );
    await settle(tester, rounds: 6);
    // Defaults are 20..2000 step 20 for a 1,00,000 target. The preview is below the fold.
    await tester.scrollUntilVisible(
      find.text('Preview'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester, rounds: 3);
    expect(find.textContaining('100 boxes'), findsOneWidget);
    expect(find.textContaining('₹1,00,000'), findsWidgets);
    expect(
      find.textContaining('adjusted so the total is exactly the target'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Create challenge'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester, rounds: 3);
    await tester.tap(find.text('Create challenge'));
    await settle(tester);
    expect(find.text('Annual board'), findsWidgets);
    expect(find.text('Add savings'), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets(
    'tap a board box, review, confirm: box completes and progress updates',
    (tester) async {
      await pumpApp(tester, db);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SavingsApp)),
      );
      await dbOp(
        tester,
        () => container.read(challengeServiceProvider).create(boardInput()),
      );
      await settle(tester);

      await tester.tap(find.text('Board'));
      await settle(tester);
      expect(find.text('Annual board'), findsWidgets);
      expect(find.text('0.0%'), findsOneWidget);

      await tester.tap(find.text('₹60'));
      await settle(tester, rounds: 6);
      await tester.tap(find.textContaining('Review 1 box'));
      await settle(tester, rounds: 6);
      expect(find.text('Confirm your savings'), findsOneWidget);

      // Nothing is recorded until the user explicitly confirms.
      final id = container.read(overviewsProvider).value!.first.challenge.id;
      var saved = await dbOp(
        tester,
        () => container.read(challengeRepositoryProvider).savedAmount(id),
      );
      expect(saved, const Money.zero());

      await tester.tap(find.text('Yes, I saved it'));
      await settle(tester);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('0.1%'), findsOneWidget); // 60 of 1,00,000

      saved = await dbOp(
        tester,
        () => container.read(challengeRepositoryProvider).savedAmount(id),
      );
      expect(saved, Money.major(60));
      await shutDown(tester, db);
    },
  );

  testWidgets('dashboard shows real totals after savings are confirmed', (
    tester,
  ) async {
    await pumpApp(tester, db);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SavingsApp)),
    );
    await dbOp(tester, () async {
      final c = await container
          .read(challengeServiceProvider)
          .create(boardInput());
      await container
          .read(savingsServiceProvider)
          .confirm(
            challengeId: c.id,
            amount: Money.major(500),
            on: DateTime(2026, 3, 2),
          );
    });
    await settle(tester);
    expect(find.text('Total saved'), findsOneWidget);
    expect(find.text('₹500'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Recent savings'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester, rounds: 3);
    expect(find.text('Annual board'), findsWidgets); // recent savings row
    await shutDown(tester, db);
  });

  testWidgets('analytics tab: empty state, then charts and filters with data', (
    tester,
  ) async {
    await pumpApp(tester, db);
    await tester.tap(find.text('Analytics'));
    await settle(tester, rounds: 6);
    expect(find.text('No analytics yet'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SavingsApp)),
    );
    await dbOp(tester, () async {
      final c = await container
          .read(challengeServiceProvider)
          .create(boardInput());
      await container
          .read(savingsServiceProvider)
          .confirm(
            challengeId: c.id,
            amount: Money.major(500),
            on: DateTime(2026, 3, 2),
          );
    });
    await settle(tester, rounds: 6);
    expect(find.text('Analytics'), findsWidgets);
    expect(find.text('Daily savings'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('₹500'), findsWidgets);

    await tester.tap(find.text('3 months'));
    await settle(tester, rounds: 6);
    expect(find.text('Weekly savings'), findsOneWidget);
    await tester.ensureVisible(find.text('1 year'));
    await tester.tap(find.text('1 year'));
    await settle(tester, rounds: 6);
    expect(find.text('Monthly savings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Consistency (overall)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Consistency (overall)'), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets(
    'first saving unlocks a badge and the achievements page shows it',
    (tester) async {
      await pumpApp(tester, db);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SavingsApp)),
      );
      await dbOp(tester, () async {
        final c = await container
            .read(challengeServiceProvider)
            .create(boardInput());
        await container
            .read(savingsServiceProvider)
            .confirm(
              challengeId: c.id,
              amount: Money.major(500),
              on: DateTime(2026, 3, 2),
            );
      });
      await settle(tester, rounds: 8);
      expect(find.textContaining('Badge'), findsWidgets); // snackbar toast

      await tester.tap(find.text('Profile'));
      await settle(tester, rounds: 6);
      expect(find.text('Achievements'), findsWidgets);
      await tester.tap(find.text('Achievements').first);
      await settle(tester, rounds: 8);
      expect(find.text('First step'), findsOneWidget);
      expect(find.textContaining('Unlocked'), findsWidgets);
      expect(find.text('Week warrior'), findsOneWidget);
      await shutDown(tester, db);
    },
  );
}
