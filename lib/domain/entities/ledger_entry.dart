import 'package:equatable/equatable.dart';

import '../../core/money/money.dart';
import 'enums.dart';

/// One immutable row of the savings ledger.
class LedgerEntry extends Equatable {
  const LedgerEntry({
    required this.id,
    required this.challengeId,
    required this.amount,
    required this.occurredOn,
    required this.kind,
    required this.entryType,
    required this.createdAt,
    this.strategyType,
    this.reversesId,
    this.note = '',
  });

  final String id;
  final String challengeId;

  /// Positive for contributions, negative for reversals.
  final Money amount;
  final DateTime occurredOn;
  final EntryKind kind;
  final EntryType entryType;
  final StrategyType? strategyType;
  final String? reversesId;
  final String note;
  final DateTime createdAt;

  bool get isReversal => entryType == EntryType.reversal;
  bool get isWithdrawal => entryType == EntryType.withdrawal;

  @override
  List<Object?> get props => [
    id,
    challengeId,
    amount,
    occurredOn,
    kind,
    entryType,
    strategyType,
    reversesId,
    note,
    createdAt,
  ];
}
