import 'package:equatable/equatable.dart';

import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import 'enums.dart';

class Challenge extends Equatable {
  const Challenge({
    required this.id,
    required this.title,
    required this.target,
    required this.startDate,
    required this.strategyType,
    required this.frequency,
    this.description = '',
    this.endDate,
    this.category = EntryKind.savings,
    this.status = ChallengeStatus.active,
    this.notes = '',
    this.config = const {},
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String title;
  final String description;
  final Money target;
  final DateTime startDate;
  final DateTime? endDate;
  final StrategyType strategyType;
  final Frequency frequency;
  final EntryKind category;
  final ChallengeStatus status;
  final String notes;

  /// Strategy-specific parameters (min/max/increment, weekdays, ...).
  final Map<String, dynamic> config;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Currency get currency => target.currency;
  bool get isDeleted => deletedAt != null;

  Challenge copyWith({
    String? title,
    String? description,
    Money? target,
    DateTime? startDate,
    DateTime? Function()? endDate,
    StrategyType? strategyType,
    Frequency? frequency,
    EntryKind? category,
    ChallengeStatus? status,
    String? notes,
    Map<String, dynamic>? config,
    DateTime? updatedAt,
  }) =>
      Challenge(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        target: target ?? this.target,
        startDate: startDate ?? this.startDate,
        endDate: endDate != null ? endDate() : this.endDate,
        strategyType: strategyType ?? this.strategyType,
        frequency: frequency ?? this.frequency,
        category: category ?? this.category,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        config: config ?? this.config,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt,
      );

  @override
  List<Object?> get props => [
        id, title, description, target, startDate, endDate, strategyType, frequency,
        category, status, notes, config, createdAt, updatedAt, deletedAt,
      ];
}
