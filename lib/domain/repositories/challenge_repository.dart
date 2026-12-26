import '../../core/money/money.dart';
import '../entities/challenge.dart';
import '../entities/enums.dart';

abstract interface class ChallengeRepository {
  Stream<List<Challenge>> watchAll({ChallengeStatus? status});
  Future<Challenge?> getById(String id);
  Future<Challenge> create(Challenge draft);
  Future<void> update(Challenge challenge);
  Future<void> setStatus(String id, ChallengeStatus status);

  /// [keepHistory] true: hide the challenge but keep its ledger for totals and
  /// analytics. false: permanently delete the challenge and all its data.
  Future<void> delete(String id, {required bool keepHistory});

  /// Saved total derived from the ledger (contributions minus reversals).
  Future<Money> savedAmount(String challengeId);
  Stream<Money> watchSavedAmount(String challengeId);
}
