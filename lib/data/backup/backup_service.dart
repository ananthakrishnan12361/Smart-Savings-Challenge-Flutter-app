import 'dart:typed_data';

import '../../domain/backup/backup_crypto.dart';
import 'backup_repository.dart';

class PassphraseRequired implements Exception {
  const PassphraseRequired();
  @override
  String toString() => 'This backup is encrypted. Enter its passphrase.';
}

class BackupFile {
  const BackupFile({
    required this.name,
    required this.bytes,
    required this.encrypted,
  });
  final String name;
  final Uint8List bytes;
  final bool encrypted;
}

class BackupPreview {
  const BackupPreview({
    required this.challenges,
    required this.entries,
    required this.encrypted,
  });
  final int challenges;
  final int entries;
  final bool encrypted;
}

/// Local export / import. Free for everyone; the user chooses where the file
/// lives. Nothing here touches the network.
class BackupService {
  BackupService(
    this._repo, {
    this._crypto = const BackupCrypto(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final BackupRepository _repo;
  final BackupCrypto _crypto;
  final DateTime Function() _clock;

  static const extension = 'ssbackup';

  String _fileName(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'smart-savings-${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}.$extension';
  }

  /// With a [passphrase] the file is AES-256-GCM encrypted; without one it is
  /// readable JSON (the UI warns the user that it then contains their data in
  /// the clear).
  Future<BackupFile> export({String? passphrase}) async {
    final now = _clock();
    final plain = await _repo.export(now: now);
    final usePass = passphrase != null && passphrase.isNotEmpty;
    return BackupFile(
      name: _fileName(now),
      bytes: usePass ? await _crypto.encrypt(plain, passphrase) : plain,
      encrypted: usePass,
    );
  }

  Future<Uint8List> _open(Uint8List bytes, String? passphrase) async {
    if (!BackupCrypto.looksEncrypted(bytes)) return bytes;
    if (passphrase == null || passphrase.isEmpty) {
      throw const PassphraseRequired();
    }
    return _crypto.decrypt(bytes, passphrase);
  }

  /// Validates the file and reports what it contains; changes nothing.
  Future<BackupPreview> preview(Uint8List bytes, {String? passphrase}) async {
    final plain = await _open(bytes, passphrase);
    final counts = _repo.inspect(plain);
    return BackupPreview(
      challenges: counts['challenges'] ?? 0,
      entries: counts['ledger_entries'] ?? 0,
      encrypted: BackupCrypto.looksEncrypted(bytes),
    );
  }

  /// Replaces all current data with the backup (all or nothing).
  Future<void> import(Uint8List bytes, {String? passphrase}) async =>
      _repo.restore(await _open(bytes, passphrase));
}
