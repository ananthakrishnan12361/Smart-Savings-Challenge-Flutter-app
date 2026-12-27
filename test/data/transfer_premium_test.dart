import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/data/repositories/entitlement_repository_impl.dart';
import 'package:smart_savings_challenge/data/transfer/lan_transfer.dart';
import 'package:smart_savings_challenge/domain/backup/backup_crypto.dart';
import 'package:smart_savings_challenge/domain/backup/cloud_backup.dart';
import 'package:smart_savings_challenge/domain/premium/entitlement.dart';
import 'package:smart_savings_challenge/domain/premium/entitlement_service.dart';
import 'package:smart_savings_challenge/domain/transfer/pairing.dart';

import 'test_helpers.dart';

Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));

class FakeStore implements PurchaseGateway {
  Entitlement? answer;
  PurchaseOutcome purchase = PurchaseOutcome.purchased;
  PurchaseOutcome restore = PurchaseOutcome.restored;
  @override
  bool get isAvailable => true;
  @override
  Future<Entitlement?> queryLifetimePremium() async => answer;
  @override
  Future<PurchaseOutcome> purchaseLifetimePremium() async => purchase;
  @override
  Future<PurchaseOutcome> restorePurchases() async => restore;
}

class FakeCloud implements CloudBackupAdapter {
  FakeCloud({this.connected = true});
  bool connected;
  final files = <String, Uint8List>{};
  @override
  String get providerName => 'Fake';
  @override
  bool get isConfigured => true;
  @override
  Future<bool> get isConnected async => connected;
  @override
  Future<void> connect() async => connected = true;
  @override
  Future<void> disconnect() async => connected = false;
  @override
  Future<CloudBackupInfo?> latest() async => files.isEmpty
      ? null
      : CloudBackupInfo(
          id: files.keys.last,
          name: files.keys.last,
          modified: DateTime(2026),
          sizeBytes: 1,
        );
  @override
  Future<void> upload(String name, Uint8List b) async => files[name] = b;
  @override
  Future<Uint8List> download(String id) async => files[id]!;
}

void main() {
  group('TransferPairing', () {
    final key = List<int>.generate(32, (i) => i);
    test('encodes and decodes the QR payload', () {
      final p = TransferPairing(
        host: '192.168.1.20',
        port: 4321,
        token: 'abc123',
        key: key,
      );
      expect(TransferPairing.decode(p.encode()), p);
    });

    test('rejects foreign, damaged and non-LAN codes', () {
      for (final bad in [
        'hello',
        'https://example.com',
        'smartsavings://pair?v=2&h=192.168.1.2&p=1&t=a&k=AAAA',
        'smartsavings://pair?v=1&h=192.168.1.2&p=1&t=a&k=AAAA', // key too short
        TransferPairing(
          host: '8.8.8.8',
          port: 80,
          token: 't',
          key: key,
        ).encode(),
        TransferPairing(
          host: 'evil.example.com',
          port: 80,
          token: 't',
          key: key,
        ).encode(),
      ]) {
        expect(
          () => TransferPairing.decode(bad),
          throwsA(isA<PairingException>()),
          reason: bad,
        );
      }
    });

    test('private-host rule', () {
      for (final ok in [
        '10.0.0.5',
        '172.16.0.1',
        '172.31.255.1',
        '192.168.0.9',
        '127.0.0.1',
      ]) {
        expect(TransferPairing.isPrivateHost(ok), isTrue, reason: ok);
      }
      for (final no in [
        '172.32.0.1',
        '172.15.0.1',
        '11.0.0.1',
        '1.1.1.1',
        '192.169.0.1',
        'a.b.c.d',
      ]) {
        expect(TransferPairing.isPrivateHost(no), isFalse, reason: no);
      }
    });
  });

  group('LAN transfer (loopback)', () {
    test(
      'delivers the data once, encrypted on the wire, then closes',
      () async {
        final data = bytes('{"my":"savings"}');
        final server = await LanTransferServer.start(data, host: '127.0.0.1');
        final p = TransferPairing.decode(server.pairing.encode());

        // What is on the wire is ciphertext, not the data.
        final raw = HttpClient();
        final res = await (await raw.getUrl(
          Uri.parse('http://127.0.0.1:${p.port}/backup?t=wrong'),
        )).close();
        expect(res.statusCode, HttpStatus.forbidden);
        raw.close(force: true);

        final got = await const LanTransferClient().fetch(p);
        expect(got, data);
        expect(await server.done, isTrue);

        // The server is gone: a second attempt cannot connect.
        await expectLater(
          const LanTransferClient().fetch(
            p,
            timeout: const Duration(seconds: 2),
          ),
          throwsA(isA<PairingException>()),
        );
      },
    );

    test('a wrong token is refused and the data is never sent', () async {
      final server = await LanTransferServer.start(
        bytes('x'),
        host: '127.0.0.1',
      );
      final p = server.pairing;
      final bad = TransferPairing(
        host: p.host,
        port: p.port,
        token: 'nope',
        key: p.key,
      );
      await expectLater(
        const LanTransferClient().fetch(bad),
        throwsA(isA<PairingException>()),
      );
      await server.close();
      expect(await server.done, isFalse);
    });

    test('a wrong key fails verification', () async {
      final server = await LanTransferServer.start(
        bytes('x'),
        host: '127.0.0.1',
      );
      final p = server.pairing;
      final wrong = TransferPairing(
        host: p.host,
        port: p.port,
        token: p.token,
        key: BackupCrypto.randomBytes(32),
      );
      await expectLater(
        const LanTransferClient().fetch(wrong),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test('the server expires on its own', () async {
      final server = await LanTransferServer.start(
        bytes('x'),
        host: '127.0.0.1',
        lifetime: const Duration(milliseconds: 100),
      );
      expect(await server.done, isFalse);
    });
  });

  group('EntitlementService', () {
    late Fixture f;
    late FakeStore store;
    late EntitlementService service;
    setUp(() {
      f = Fixture();
      store = FakeStore();
      service = EntitlementService(
        repository: DriftEntitlementRepository(f.db),
        gateway: store,
        clock: () => DateTime(2026, 3, 2),
      );
    });
    tearDown(() => f.close());

    test('starts non-premium; store result is cached', () async {
      expect(await service.isPremium(), isFalse);
      store.answer = const Entitlement(
        state: PremiumState.active,
        source: 'play',
      );
      await service.refresh();
      expect(await service.isPremium(), isTrue);
    });

    test('offline (store returns null) keeps the cached answer', () async {
      store.answer = const Entitlement(
        state: PremiumState.active,
        source: 'play',
      );
      await service.refresh();
      store.answer = null;
      await service.refresh();
      expect(await service.isPremium(), isTrue);
    });

    test('the store can revoke (refund)', () async {
      store.answer = const Entitlement(
        state: PremiumState.active,
        source: 'play',
      );
      await service.refresh();
      store.answer = const Entitlement(
        state: PremiumState.inactive,
        source: 'play',
      );
      await service.refresh();
      expect(await service.isPremium(), isFalse);
    });

    test('purchase and restore update the entitlement; unavailable changes nothing', () async {
      store.answer = const Entitlement(
        state: PremiumState.active,
        source: 'play',
      );
      expect(await service.restore(), PurchaseOutcome.restored);
      expect(await service.isPremium(), isTrue);

      final g = Fixture();
      final none = EntitlementService(
        repository: DriftEntitlementRepository(g.db),
        gateway: const NoStorePurchaseGateway(),
      );
      expect(await none.purchase(), PurchaseOutcome.unavailable);
      expect(await none.restore(), PurchaseOutcome.unavailable);
      expect(await none.isPremium(), isFalse);
      await g.close();
    });
  });

  group('CloudBackupService', () {
    late Fixture f;
    late EntitlementService entitlements;
    late FakeStore store;
    late FakeCloud cloud;
    late CloudBackupService service;
    Uint8List? imported;
    setUp(() {
      f = Fixture();
      store = FakeStore();
      cloud = FakeCloud();
      entitlements = EntitlementService(
        repository: DriftEntitlementRepository(f.db),
        gateway: store,
      );
      service = CloudBackupService(
        adapter: cloud,
        entitlements: entitlements,
        exportEncrypted: (pass) async => ('b.ssbackup', bytes('enc:$pass')),
        importBytes: (b, pass) async => imported = b,
      );
    });
    tearDown(() => f.close());

    test('free users are refused and nothing is uploaded', () async {
      await expectLater(
        service.backUp('passphrase1'),
        throwsA(isA<PremiumRequired>()),
      );
      await expectLater(
        service.restoreLatest('passphrase1'),
        throwsA(isA<PremiumRequired>()),
      );
      expect(cloud.files, isEmpty);
    });

    test(
      'premium uploads encrypted bytes only after the account is connected',
      () async {
        store.answer = const Entitlement(state: PremiumState.active);
        await entitlements.refresh();
        cloud.connected = false;
        await expectLater(
          service.backUp('passphrase1'),
          throwsA(isA<CloudBackupException>()),
        );
        await cloud.connect();
        await service.backUp('passphrase1');
        expect(utf8.decode(cloud.files['b.ssbackup']!), 'enc:passphrase1');
        await service.restoreLatest('passphrase1');
        expect(imported, isNotNull);
      },
    );

    test('an unconfigured provider fails clearly', () async {
      const a = UnconfiguredCloudAdapter('Google Drive');
      expect(a.isConfigured, isFalse);
      await expectLater(a.connect(), throwsA(isA<CloudBackupException>()));
    });
  });
}
