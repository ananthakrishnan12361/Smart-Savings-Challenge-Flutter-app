import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dev/demo_data.dart';
import 'main.dart';

/// Demo build: starts the normal app, but fills an empty database with sample
/// challenges first. Build with `--flavor demo -t lib/main_demo.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  try {
    await seedDemoData(container);
  } catch (e) {
    debugPrint('Demo seeding failed: $e');
  }
  runApp(
    UncontrolledProviderScope(container: container, child: const SavingsApp()),
  );
}
