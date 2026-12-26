import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: SafeArea(
          child: EmptyState(
            icon: Icons.insights_rounded,
            title: 'Analytics',
            message: 'Charts appear once you record savings. Coming in Phase 7.',
          ),
        ),
      );
}
