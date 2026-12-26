import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';

class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: SafeArea(
          child: EmptyState(
            icon: Icons.flag_rounded,
            title: 'No challenges yet',
            message: 'Create your first savings challenge. Coming in Phase 5.',
          ),
        ),
      );
}
