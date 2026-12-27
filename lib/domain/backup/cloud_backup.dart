import 'dart:typed_data';

import '../premium/entitlement_service.dart';

class CloudBackupException implements Exception {
  const CloudBackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PremiumRequired implements Exception {
  const PremiumRequired();
  @override
  String toString() => 'Cloud backup is a Premium feature.';
}

class CloudBackupInfo {
  const CloudBackupInfo({
    required this.id,
    required this.name,
    required this.modified,
    required this.sizeBytes,
  });
  final String id;
  final String name;
  final DateTime modified;
  final int sizeBytes;
}

/// One cloud destination (Google Drive now, iCloud later). Each lives behind
/// this interface so the app, tests and the other providers never depend on it.
/// Only ever receives already-encrypted bytes, and only after the user has
/// explicitly connected the account.
abstract interface class CloudBackupAdapter {
  String get providerName;

  /// False when this build has no credentials for the provider.
  bool get isConfigured;
  Future<bool> get isConnected;
  Future<void> connect();
  Future<void> disconnect();
  Future<CloudBackupInfo?> latest();
  Future<void> upload(String name, Uint8List encryptedBytes);
  Future<Uint8List> download(String id);
}

/// Placeholder until OAuth credentials exist (see PREMIUM_FEATURES.md).
class UnconfiguredCloudAdapter implements CloudBackupAdapter {
  const UnconfiguredCloudAdapter(this.providerName);
  @override
  final String providerName;
  @override
  bool get isConfigured => false;
  @override
  Future<bool> get isConnected async => false;

  CloudBackupException get _err => CloudBackupException(
    '$providerName backup is not set up in this build yet.',
  );
  @override
  Future<void> connect() async => throw _err;
  @override
  Future<void> disconnect() async {}
  @override
  Future<CloudBackupInfo?> latest() async => throw _err;
  @override
  Future<void> upload(String name, Uint8List encryptedBytes) async =>
      throw _err;
  @override
  Future<Uint8List> download(String id) async => throw _err;
}

/// Premium-gated, always-encrypted cloud backup on top of any adapter.
class CloudBackupService {
  CloudBackupService({
    required this.adapter,
    required this.entitlements,
    required this.exportEncrypted,
    required this.importBytes,
  });

  final CloudBackupAdapter adapter;
  final EntitlementService entitlements;
  final Future<(String name, Uint8List bytes)> Function(String passphrase)
  exportEncrypted;
  final Future<void> Function(Uint8List bytes, String passphrase) importBytes;

  Future<void> _requirePremium() async {
    if (!await entitlements.isPremium()) throw const PremiumRequired();
  }

  Future<void> backUp(String passphrase) async {
    await _requirePremium();
    if (!await adapter.isConnected) {
      throw const CloudBackupException('Connect your account first.');
    }
    final (name, bytes) = await exportEncrypted(passphrase);
    await adapter.upload(name, bytes);
  }

  Future<void> restoreLatest(String passphrase) async {
    await _requirePremium();
    final info = await adapter.latest();
    if (info == null) {
      throw const CloudBackupException('No backup found in your account.');
    }
    await importBytes(await adapter.download(info.id), passphrase);
  }
}
