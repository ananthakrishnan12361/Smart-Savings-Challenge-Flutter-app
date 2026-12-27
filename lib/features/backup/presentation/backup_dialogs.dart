import 'package:material_ui/material_ui.dart';

/// Asks for a passphrase. With [confirm] the user must type it twice (used
/// when creating a backup; there is no recovery if it is forgotten).
Future<String?> askPassphrase(
  BuildContext context, {
  required String title,
  required String message,
  bool confirm = false,
  String action = 'Continue',
}) {
  final a = TextEditingController();
  final b = TextEditingController();
  String? error;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              const SizedBox(height: 12),
              TextField(
                controller: a,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Passphrase'),
              ),
              if (confirm) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: b,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Repeat passphrase',
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (confirm && a.text.length < 8) {
                setState(() => error = 'Use at least 8 characters.');
              } else if (confirm && a.text != b.text) {
                setState(() => error = 'The two passphrases do not match.');
              } else if (a.text.isEmpty) {
                setState(() => error = 'Enter the passphrase.');
              } else {
                Navigator.pop(ctx, a.text);
              }
            },
            child: Text(action),
          ),
        ],
      ),
    ),
  );
}
