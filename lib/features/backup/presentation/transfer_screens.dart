import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../data/backup/backup_repository.dart';
import '../../../data/transfer/lan_transfer.dart';
import '../../../domain/transfer/pairing.dart';
import 'backup_screen.dart';

/// Sender: serves one encrypted copy on the local network and shows the QR.
class TransferSendScreen extends ConsumerStatefulWidget {
  const TransferSendScreen({super.key});
  @override
  ConsumerState<TransferSendScreen> createState() => _SendState();
}

class _SendState extends ConsumerState<TransferSendScreen> {
  LanTransferServer? _server;
  String? _error;
  bool? _delivered;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final bytes = await ref.read(backupRepositoryProvider).export();
      final s = await LanTransferServer.start(bytes);
      if (!mounted) {
        await s.close();
        return;
      }
      setState(() => _server = s);
      final ok = await s.done;
      if (mounted) setState(() => _delivered = ok);
    } on PairingException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start the transfer: $e');
    }
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final code = _server?.pairing.encode();
    return Scaffold(
      appBar: AppBar(title: const Text('Send to another phone')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (_error != null)
                Text(_error!, style: TextStyle(color: t.colorScheme.error))
              else if (_delivered == true) ...[
                const Icon(
                  Icons.check_circle_rounded,
                  size: 64,
                  color: Colors.green,
                ),
                const SizedBox(height: 12),
                Text(
                  'Sent. The other phone now has your data.',
                  textAlign: TextAlign.center,
                  style: t.textTheme.titleMedium,
                ),
              ] else if (_delivered == false)
                const Text(
                  'The transfer ended without being received. Go back and start again.',
                )
              else if (code == null)
                const Center(child: CircularProgressIndicator())
              else ...[
                Text(
                  'On the other phone open Backup & transfer > Receive, then scan this code. '
                  'It works once and expires in 5 minutes.',
                  style: t.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: QrImageView(data: code, size: 240),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'The QR holds only the connection details and a one-time key. Your savings data is encrypted and goes directly between the two phones.',
                  style: t.textTheme.bodySmall,
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) showMessage(context, 'Code copied.');
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy code instead'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Receiver: scan (or paste) the code, fetch, then confirm before replacing.
class TransferReceiveScreen extends ConsumerStatefulWidget {
  const TransferReceiveScreen({super.key});
  @override
  ConsumerState<TransferReceiveScreen> createState() => _ReceiveState();
}

class _ReceiveState extends ConsumerState<TransferReceiveScreen> {
  final _paste = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _handle(String text) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pairing = TransferPairing.decode(text);
      final data = await const LanTransferClient().fetch(pairing);
      if (!mounted) return;
      final done = await restoreWithConfirmation(context, ref, data);
      if (done && mounted) context.pop();
    } on PairingException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on BackupFormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Receive from another phone')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                'On the other phone open Backup & transfer > Send, then point this camera at its QR code. Both phones must be on the same Wi-Fi.',
                style: t.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 280,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: MobileScanner(
                    onDetect: (capture) {
                      final v = capture.barcodes
                          .map((b) => b.rawValue)
                          .whereType<String>()
                          .firstOrNull;
                      if (v != null) unawaited(_handle(v));
                    },
                    errorBuilder: (_, e) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Camera unavailable. Paste the code below instead.',
                          textAlign: TextAlign.center,
                          style: t.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _paste,
                decoration: const InputDecoration(
                  labelText: 'Or paste the code',
                  hintText: 'smartsavings://pair?...',
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : () => _handle(_paste.text),
                child: Text(_busy ? 'Connecting...' : 'Receive'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: t.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
