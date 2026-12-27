import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_savings_challenge/core/database/database_providers.dart';
import 'package:smart_savings_challenge/dev/demo_data.dart';
import 'package:smart_savings_challenge/main.dart';
import 'package:smart_savings_challenge/routing/app_router.dart';

import 'data/test_helpers.dart';
import 'widget_test.dart' show dbOp, settle, shutDown;
import 'widget_test.dart' as w;

/// Opens every screen with realistic data on a small phone with large text
/// and fails on any layout overflow or exception.
void main() {
  for (final cfg in const [(360.0, 640.0, 1.0), (360.0, 640.0, 1.4)]) {
    testWidgets(
      'every page renders without overflow at ${cfg.$1.toInt()}x${cfg.$2.toInt()}, text x${cfg.$3}',
      (tester) async {
        final db = memoryDb();
        await w.pumpApp(tester, db);
        tester.view.physicalSize = Size(cfg.$1, cfg.$2);
        tester.platformDispatcher.textScaleFactorTestValue = cfg.$3;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SavingsApp)),
        );
        await dbOp(tester, () => seedDemoData(container));
        await settle(tester, rounds: 6);
        final router = container.read(appRouterProvider);
        final ids = (await dbOp(
          tester,
          () => container.read(challengeRepositoryProvider).watchAll().first,
        )).map((c) => c.id).toList();

        var page = '';
        final problems = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (d) {
          final text = d.toString();
          final m = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(text);
          problems.add(
            '[$page] ${d.exceptionAsString()} @ ${m?.group(0) ?? '?'}',
          );
        };

        Future<void> visit(String path, {bool scroll = true}) async {
          page = path;
          router.go(path);
          await settle(tester, rounds: 6);
          if (scroll) {
            final s = find.byType(Scrollable);
            if (s.evaluate().isNotEmpty) {
              for (var i = 0; i < 6; i++) {
                await tester.drag(s.last, const Offset(0, -500));
                await tester.pump(const Duration(milliseconds: 200));
              }
            }
          }
        }

        for (final p in [
          '/home',
          '/challenges',
          '/board',
          '/analytics',
          '/settings',
          '/achievements',
          '/notifications',
          '/backup',
          '/premium',
          '/challenges/new',
        ]) {
          await visit(p);
        }
        // Every strategy variant of the create form.
        page = '/challenges/new (strategies)';
        router.go('/challenges/new');
        await settle(tester, rounds: 6);
        for (final name in const [
          'Fixed daily savings',
          'Progressive daily savings',
          'Weekly savings',
          'Monthly savings',
          '52-week challenge',
          'Custom schedule',
          'Number savings board',
        ]) {
          page = '/challenges/new ($name)';
          await tester.ensureVisible(find.text(name));
          await tester.tap(find.text(name));
          await settle(tester, rounds: 4);
        }
        for (final id in ids) {
          await visit('/challenge/$id');
          await visit('/challenge/$id/history');
        }
        FlutterError.onError = previous;
        await shutDown(tester, db);
        expect(problems.toSet().toList(), isEmpty);
      },
    );
  }
}
