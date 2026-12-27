import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/backup/backup_repository.dart';
import 'package:smart_savings_challenge/data/backup/backup_service.dart';
import 'package:smart_savings_challenge/data/repositories/entitlement_repository_impl.dart';
import 'package:smart_savings_challenge/data/repositories/settings_repository_impl.dart';
import 'package:smart_savings_challenge/domain/backup/backup_crypto.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/premium/entitlement.dart';
import 'package:smart_savings_challenge/domain/services/challenge_planner.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';
import 'package:smart_savings_challenge/domain/usecases/challenge_service.dart';
import 'package:smart_savings_challenge/domain/usecases/overview_usecase.dart';
import 'package:smart_savings_challenge/domain/usecases/savings_service.dart';

import 'test_helpers.dart';

const fast = BackupCrypto(iterations: 2000);

Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  group('BackupCrypto', () {
    test('round trip, and ciphertext does not contain the plaintext', () async {
      final plain = bytes('{"secret":"salary 1,00,000"}');
      final enc = await fast.encrypt(plain, 'correct horse');
      expect(BackupCrypto.looksEncrypted(enc), isTrue);
      expect(utf8.decode(enc), isNot(contains('salary')));
      expect(await fast.decrypt(enc, 'correct horse'), plain);
    });

    test(
      'two encryptions of the same data differ (fresh salt and nonce)',
      () async {
        final plain = bytes('same');
        final a = await fast.encrypt(plain, 'passphrase1');
        final b = await fast.encrypt(plain, 'passphrase1');
        expect(a, isNot(b));
      },
    );

    test('wrong passphrase and tampering are rejected', () async {
      final enc = await fast.encrypt(bytes('data'), 'passphrase1');
      expect(
        () => fast.decrypt(enc, 'passphrase2'),
        throwsA(isA<BackupCryptoException>()),
      );
      final j = jsonDecode(utf8.decode(enc)) as Map<String, dynamic>;
      // flip the iteration count in the (authenticated) header
      j['iter'] = 3000;
      expect(
        () => fast.decrypt(bytes(jsonEncode(j)), 'passphrase1'),
        throwsA(isA<BackupCryptoException>()),
      );
      // flip a ciphertext byte
      final ct = base64Decode(j['ct'] as String);
      ct[0] ^= 1;
      j['iter'] = 2000;
      j['ct'] = base64Encode(ct);
      expect(
        () => fast.decrypt(bytes(jsonEncode(j)), 'passphrase1'),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test(
      'short passphrases are refused; random key helpers round trip',
      () async {
        expect(
          () => fast.encrypt(bytes('x'), 'short'),
          throwsA(isA<BackupCryptoException>()),
        );
        final key = BackupCrypto.randomBytes(32);
        final enc = await BackupCrypto.encryptWithKey(bytes('hello'), key);
        expect(await BackupCrypto.decryptWithKey(enc, key), bytes('hello'));
        expect(
          () => BackupCrypto.decryptWithKey(enc, BackupCrypto.randomBytes(32)),
          throwsA(isA<BackupCryptoException>()),
        );
      },
    );
  });

  group('Backup export / import', () {
    late Fixture src;
    late Fixture dst;
    late BackupService srcService;
    late BackupService dstService;
    final now = DateTime(2026, 3, 2, 10);

    Future<void> seed(Fixture f) async {
      final registry = StrategyRegistry.defaults();
      final challenges = ChallengeService(
        challenges: f.challenges,
        boards: f.boards,
        registry: registry,
        runInTransaction: <T>(Future<T> Function() a) => f.db.transaction(a),
        clock: () => now,
      );
      final savings = SavingsService(
        ledger: f.ledger,
        challenges: f.challenges,
        overviews: OverviewUseCase(
          challenges: f.challenges,
          ledger: f.ledger,
          planner: ChallengePlanner(registry),
        ),
        clock: () => now,
      );
      final c = await challenges.create(
        NewChallengeInput(
          title: 'Trip',
          currency: Currency.inr,
          strategyType: StrategyType.numberBoard,
          params: {
            'minMinor': 2000,
            'incrementMinor': 2000,
            'maxMinor': 200000,
          },
          startDate: DateTime(2026, 3, 1),
          target: Money.major(100000),
          frequency: Frequency.daily,
        ),
      );
      final out = await savings.confirm(
        challengeId: c.id,
        amount: Money.major(500),
        on: DateTime(2026, 3, 2),
      );
      await savings.reverse(out.entries.single); // a reversal pair, self-FK
      await savings.confirm(
        challengeId: c.id,
        amount: Money.major(300),
        on: DateTime(2026, 3, 2),
      );
      await DriftSettingsRepository(f.db).set('currency', 'USD');
    }

    setUp(() async {
      src = Fixture();
      dst = Fixture();
      srcService = BackupService(
        BackupRepository(src.db),
        crypto: fast,
        clock: () => now,
      );
      dstService = BackupService(
        BackupRepository(dst.db),
        crypto: fast,
        clock: () => now,
      );
      await seed(src);
    });
    tearDown(() async {
      await src.close();
      await dst.close();
    });

    test(
      'plain round trip reproduces challenges, boards, ledger and settings',
      () async {
        final file = await srcService.export();
        expect(file.encrypted, isFalse);
        expect(file.name, 'smart-savings-20260302-1000.ssbackup');
        final p = await dstService.preview(file.bytes);
        expect(p.challenges, 1);
        expect(p.entries, 3); // contribution, reversal, contribution
        await dstService.import(file.bytes);

        final a = await src.challenges.watchAll().first;
        final b = await dst.challenges.watchAll().first;
        expect(b.map((c) => c.id), a.map((c) => c.id));
        expect(
          await dst.challenges.savedAmount(b.single.id),
          Money.major(300),
          reason: 'ledger totals survive, reversal netted out',
        );
        final board = await dst.boards.boardForChallenge(b.single.id);
        expect(board, isNotNull);
        expect(
          await DriftSettingsRepository(dst.db).get<String>('currency'),
          'USD',
        );
      },
    );

    test('encrypted round trip needs the passphrase', () async {
      final file = await srcService.export(passphrase: 'my passphrase');
      expect(file.encrypted, isTrue);
      expect(
        () => dstService.import(file.bytes),
        throwsA(isA<PassphraseRequired>()),
      );
      expect(
        () => dstService.import(file.bytes, passphrase: 'wrong wrong'),
        throwsA(isA<BackupCryptoException>()),
      );
      expect(await dst.challenges.watchAll().first, isEmpty);
      await dstService.import(file.bytes, passphrase: 'my passphrase');
      expect(await dst.challenges.watchAll().first, hasLength(1));
    });

    test('import replaces existing data entirely', () async {
      await seed(dst); // dst already has its own data
      final other = await dst.challenges.watchAll().first;
      final file = await srcService.export();
      await dstService.import(file.bytes);
      final after = await dst.challenges.watchAll().first;
      expect(after, hasLength(1));
      expect(
        after.single.id,
        (await src.challenges.watchAll().first).single.id,
      );
      expect(other, isNotEmpty);
    });

    test(
      'a broken or foreign file is rejected and existing data is untouched',
      () async {
        await seed(dst);
        final before = await dst.challenges.watchAll().first;
        for (final bad in [
          bytes('not json'),
          bytes('{"format":"something-else"}'),
          bytes(
            '{"format":"smart-savings-backup","version":99,"schemaVersion":1,"tables":{}}',
          ),
          bytes(
            '{"format":"smart-savings-backup","version":1,"schemaVersion":99,"tables":{}}',
          ),
        ]) {
          await expectLater(
            dstService.import(bad),
            throwsA(isA<BackupFormatException>()),
          );
        }
        // Valid header but a corrupt row: the transaction must roll back.
        final good = jsonDecode(
          utf8.decode((await srcService.export()).bytes),
        ) as Map<String, dynamic>;
        ((good['tables'] as Map)['ledger_entries'] as List).add({'id': 'x'});
        await expectLater(
          dstService.import(bytes(jsonEncode(good))),
          throwsA(isA<BackupFormatException>()),
        );
        expect(await dst.challenges.watchAll().first, before);
      },
    );

    test('premium status is never exported or imported', () async {
      final repo = DriftEntitlementRepository(src.db);
      await repo.save(
        const Entitlement(state: PremiumState.active, source: 'play'),
      );
      final file = await srcService.export();
      expect(utf8.decode(file.bytes), isNot(contains('lifetime_premium')));
      await dstService.import(file.bytes);
      expect(
        (await DriftEntitlementRepository(dst.db).get()).isPremium,
        isFalse,
      );
    });
  });
}
