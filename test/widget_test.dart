import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/main.dart';

void main() {
  testWidgets('shell shows dashboard and navigates between tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SavingsApp()));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('Total saved'), findsOneWidget);

    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Charts appear once you record savings. Coming in Phase 7.'), findsOneWidget);
  });
}
