import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';

class SavingsBoardScreen extends StatelessWidget {
  const SavingsBoardScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: SafeArea(
          child: EmptyState(
            icon: Icons.grid_view_rounded,
            title: 'Savings board',
            message: 'Pick a challenge to see its interactive board. Coming in Phase 4-5.',
          ),
        ),
      );
}
