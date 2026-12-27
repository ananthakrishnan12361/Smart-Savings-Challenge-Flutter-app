import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/database/database_providers.dart';
import 'package:smart_savings_challenge/core/providers/app_providers.dart';
import 'package:smart_savings_challenge/dev/demo_data.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';

import '../data/test_helpers.dart';

void main() {
  test('demo data seeds a realistic, consistent set once', () async {
    final db = memoryDb();
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 6, 15, 10)),
      ],
    );
    await seedDemoData(c);
    final list = await c
        .read(overviewUseCaseProvider)
        .loadAll(DateTime(2026, 6, 15, 10));
    expect(
      list.map((o) => o.challenge.title),
      containsAll([
        'New phone fund',
        'Daily Rs 100 habit',
        'Emergency fund',
        'Index fund SIP',
        'Birthday gift',
      ]),
    );
    final gift = list.firstWhere((o) => o.challenge.title == 'Birthday gift');
    expect(gift.challenge.status, ChallengeStatus.completed);
    final habit = list.firstWhere((o) => o.challenge.title.startsWith('Daily'));
    expect(habit.streak.currentStreak, greaterThan(5));
    expect(habit.streak.missedCount, 3);
    expect(list.every((o) => o.saved.minor > 0), isTrue);
    // Seeding twice does not duplicate.
    await seedDemoData(c);
    expect(
      (await c.read(challengeRepositoryProvider).watchAll().first).length,
      5,
    );
    c.dispose();
    await db.close();
  });
}
