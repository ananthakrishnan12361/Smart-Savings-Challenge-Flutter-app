import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/money/currency.dart';
import '../core/money/money.dart';
import '../core/providers/app_providers.dart';
import '../core/database/database_providers.dart';
import '../core/utils/calendar.dart';
import '../domain/entities/enums.dart';
import '../domain/usecases/challenge_service.dart';

/// Sample data for screenshots and hands-on UI testing. It is used ONLY by the
/// demo entry point (`lib/main_demo.dart`, built as the separate "demo"
/// flavor). The production app (`lib/main.dart`) never imports this file.
Future<void> seedDemoData(ProviderContainer c) async {
  final existing = await c.read(challengeRepositoryProvider).watchAll().first;
  if (existing.isNotEmpty) return;

  final today = dateOnly(c.read(clockProvider)());
  final challenges = c.read(challengeServiceProvider);
  final savings = c.read(savingsServiceProvider);
  final boards = c.read(boardRepositoryProvider);

  // 1. The classic board: 100 boxes summing exactly to Rs 1,00,000.
  final phone = await challenges.create(
    NewChallengeInput(
      title: 'New phone fund',
      description: 'Pick any box, save that amount, tick it off.',
      currency: Currency.inr,
      strategyType: StrategyType.numberBoard,
      params: {'minMinor': 2000, 'incrementMinor': 2000, 'maxMinor': 200000},
      startDate: addDays(today, -49),
      endDate: addDays(today, 130),
      target: Money.major(100000),
      frequency: Frequency.weekly,
    ),
  );
  final board = (await boards.boardForChallenge(phone.id))!;
  final items = await boards.watchItems(board.id).first;
  // A few boxes each week for the last 7 weeks (varied sizes).
  const picks = [3, 17, 8, 42, 25, 60, 12, 77, 5, 31, 50, 9, 66, 21, 38, 14];
  for (var i = 0; i < picks.length; i++) {
    final item = items.firstWhere((b) => b.sequence == picks[i]);
    final daysAgo = 47 - (i * 3);
    await savings.completeBoxes(
      challengeId: phone.id,
      boxIds: [item.id],
      on: addDays(today, -(daysAgo < 0 ? 0 : daysAgo)),
    );
  }

  // 2. Daily habit with a live streak and a few missed days.
  final habit = await challenges.create(
    NewChallengeInput(
      title: 'Daily Rs 100 habit',
      currency: Currency.inr,
      strategyType: StrategyType.fixedDaily,
      params: {'amountMinor': 10000},
      startDate: addDays(today, -24),
      endDate: addDays(today, 35),
    ),
  );
  const missed = {-17, -16, -9};
  for (var d = -24; d <= -1; d++) {
    if (missed.contains(d)) continue;
    await savings.confirm(
      challengeId: habit.id,
      amount: Money.major(100),
      on: addDays(today, d),
    );
  }
  // A mistaken entry that was reversed (shows the audit trail in History).
  final slip = await savings.confirm(
    challengeId: habit.id,
    amount: Money.major(1000),
    on: addDays(today, -2),
    note: 'Typed one zero too many',
  );
  await savings.reverse(slip.entries.single, note: 'Entered by mistake');

  // 3. Weekly Saturday saving.
  final weekly = await challenges.create(
    NewChallengeInput(
      title: 'Emergency fund',
      currency: Currency.inr,
      strategyType: StrategyType.weekly,
      params: {
        'weekdays': [6],
        'amountMinor': 200000,
      },
      startDate: addDays(today, -70),
      endDate: addDays(today, 200),
    ),
  );
  for (var d = -70; d <= 0; d++) {
    final day = addDays(today, d);
    if (day.weekday == DateTime.saturday && d != -21) {
      await savings.confirm(
        challengeId: weekly.id,
        amount: Money.major(2000),
        on: day,
      );
    }
  }

  // 4. A monthly investment (tracked separately from savings).
  final sip = await challenges.create(
    NewChallengeInput(
      title: 'Index fund SIP',
      currency: Currency.inr,
      category: EntryKind.investment,
      strategyType: StrategyType.monthly,
      params: {'dayOfMonth': 5, 'amountMinor': 500000},
      startDate: DateTime(today.year, today.month - 4, 1),
      endDate: DateTime(today.year, today.month + 8, 28),
    ),
  );
  for (var m = -4; m <= 0; m++) {
    final on = DateTime(today.year, today.month + m, 5);
    if (!on.isAfter(today)) {
      await savings.confirm(
        challengeId: sip.id,
        amount: Money.major(5000),
        on: on,
        kind: EntryKind.investment,
      );
    }
  }

  // 5. A finished challenge (completed, with its celebration badge).
  final gift = await challenges.create(
    NewChallengeInput(
      title: 'Birthday gift',
      currency: Currency.inr,
      strategyType: StrategyType.fixedDaily,
      params: {'amountMinor': 5000},
      startDate: addDays(today, -40),
      endDate: addDays(today, -31),
    ),
  );
  for (var d = -40; d <= -31; d++) {
    await savings.confirm(
      challengeId: gift.id,
      amount: Money.major(50),
      on: addDays(today, d),
    );
  }
}
