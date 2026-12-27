import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../data/backup/backup_service.dart';
import '../../../domain/backup/backup_crypto.dart';
import 'backup_dialogs.dart';

/// Restores [bytes] (already read from a file or received from a phone) after
/// showing exactly what will happen. Returns true if data was replaced.
Future<bool> restoreWithConfirmation(
  BuildContext context,
  WidgetRef ref,
  Uint8List bytes, {
  String? passphrase,
}) async {
  final service = ref.read(backupServiceProvider);
  try {
    BackupPreview preview;
    try {
      preview = await service.preview(bytes, passphrase: passphrase);
    } on PassphraseRequired {
      if (!context.mounted) return false;
      final pass = await askPassphrase(
        context,
        title: 'Encrypted backup',
        message: 'Enter the passphrase you chose when you made this backup.',
        action: 'Unlock',
      );
      if (pass == null) return false;
      passphrase = pass;
      preview = await service.preview(bytes, passphrase: passphrase);
    }
    if (!context.mounted) return false;
    final ok = await confirmDialog(
      context,
      title: 'Replace data on this device?',
      message:
          'This backup has ${preview.challenges} challenge(s) and ${preview.entries} recorded entries. '
          'Restoring REPLACES everything currently in the app. This cannot be undone.',
      confirmLabel: 'Replace my data',
      destructive: true,
    );
    if (!ok) return false;
    await service.import(bytes, passphrase: passphrase);
    if (context.mounted) showMessage(context, 'Backup restored.');
    return true;
  } on PassphraseRequired {
    return false;
  } catch (e) {
    if (context.mounted) showMessage(context, '$e', error: true);
    return false;
  }
}

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final encrypt = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export backup'),
        content: const Text(
          'Encrypting protects your savings data if the file is shared or lost. '
          'You will need the passphrase to restore it, and it cannot be recovered if you forget it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Without encryption'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Encrypt'),
          ),
        ],
      ),
    );
    if (encrypt == null || !context.mounted) return;
    String? pass;
    if (encrypt) {
      pass = await askPassphrase(
        context,
        title: 'Choose a passphrase',
        message: 'At least 8 characters. Write it down somewhere safe.',
        confirm: true,
        action: 'Encrypt & save',
      );
      if (pass == null || !context.mounted) return;
    }
    try {
      final file = await ref
          .read(backupServiceProvider)
          .export(passphrase: pass);
      final saved = await ref
          .read(fileGatewayProvider)
          .save(file.name, file.bytes);
      if (context.mounted) {
        showMessage(
          context,
          saved
              ? (file.encrypted
                    ? 'Encrypted backup saved.'
                    : 'Backup saved (not encrypted).')
              : 'Export cancelled.',
        );
      }
    } on BackupCryptoException catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    } catch (e) {
      if (context.mounted) {
        showMessage(context, 'Could not save: $e', error: true);
      }
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    try {
      final picked = await ref.read(fileGatewayProvider).pick();
      if (picked == null || !context.mounted) return;
      await restoreWithConfirmation(context, ref, picked.bytes);
    } catch (e) {
      if (context.mounted) {
        showMessage(context, 'Could not open the file: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final premium = ref.watch(isPremiumProvider);
    final cloud = ref.watch(cloudAdapterProvider);
    Widget tile(
      IconData icon,
      String title,
      String sub,
      VoidCallback? onTap, {
      Widget? trailing,
    }) => Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(sub),
        trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & transfer')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                'Your data lives only on this device. Back it up to a file you control, or move it to another phone.',
                style: t.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Free', style: t.textTheme.titleMedium),
              const SizedBox(height: 8),
              tile(
                Icons.upload_file_rounded,
                'Export backup',
                'Save a file (optionally encrypted) wherever you like.',
                () => _export(context, ref),
              ),
              tile(
                Icons.download_rounded,
                'Restore from file',
                'Replaces the data on this device with a backup.',
                () => _import(context, ref),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Phone to phone', style: t.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (kIsWeb)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Phone-to-phone transfer is available in the Android app.',
                    ),
                  ),
                )
              else ...[
                tile(
                  Icons.qr_code_2_rounded,
                  'Send to another phone',
                  'Shows a QR code. Both phones must be on the same Wi-Fi.',
                  () => context.push('/backup/send'),
                ),
                tile(
                  Icons.qr_code_scanner_rounded,
                  'Receive from another phone',
                  'Scan the QR code shown on the sending phone.',
                  () => context.push('/backup/receive'),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Text('Cloud backup', style: t.textTheme.titleMedium),
                  const SizedBox(width: 8),
                  const Chip(
                    label: Text('Premium'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              tile(
                Icons.cloud_upload_outlined,
                '${cloud.providerName} backup',
                premium
                    ? (cloud.isConfigured
                          ? 'Encrypted file in your own Drive. Only after you connect.'
                          : 'Not set up in this build yet.')
                    : 'Encrypted backup to your own Google Drive. Requires Premium.',
                () => context.push('/premium'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
