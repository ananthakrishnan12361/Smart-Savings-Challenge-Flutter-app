import 'package:equatable/equatable.dart';

import '../../core/money/money.dart';
import 'enums.dart';

class SavingsBoard extends Equatable {
  const SavingsBoard({
    required this.id,
    required this.challengeId,
    required this.title,
    required this.target,
    required this.algorithm,
    required this.createdAt,
    this.config = const {},
  });

  final String id;
  final String challengeId;
  final String title;
  final Money target;
  final String algorithm;
  final Map<String, dynamic> config;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    challengeId,
    title,
    target,
    algorithm,
    config,
    createdAt,
  ];
}

class BoardItem extends Equatable {
  const BoardItem({
    required this.id,
    required this.boardId,
    required this.amount,
    required this.sequence,
    this.status = BoardItemStatus.pending,
    this.completedEntryId,
    this.completedAt,
    this.dueDate,
  });

  final String id;
  final String boardId;
  final Money amount;
  final int sequence;
  final BoardItemStatus status;
  final String? completedEntryId;
  final DateTime? completedAt;
  final DateTime? dueDate;

  bool get isCompleted => status == BoardItemStatus.completed;

  @override
  List<Object?> get props => [
    id,
    boardId,
    amount,
    sequence,
    status,
    completedEntryId,
    completedAt,
    dueDate,
  ];
}

/// Board summary values shown above the grid.
class BoardProgress extends Equatable {
  const BoardProgress({
    required this.total,
    required this.completed,
    required this.totalBoxes,
    required this.completedBoxes,
  });
  final Money total;
  final Money completed;
  final int totalBoxes;
  final int completedBoxes;

  Money get remaining => total - completed;
  int get pendingBoxes => totalBoxes - completedBoxes;
  double get percent => completed.percentOf(total);

  @override
  List<Object?> get props => [total, completed, totalBoxes, completedBoxes];
}

/// Result of syncing a board with the money saved on its challenge.
///
/// Saved money that is not yet matched to boxes is the board "credit". Boxes
/// fill in order while the credit covers them; what is left over shows as
/// partial progress on the next pending box.
class BoardFill extends Equatable {
  const BoardFill({
    this.filled = const [],
    this.unfilled = const [],
    required this.credit,
    this.next,
  });
  final List<BoardItem> filled;
  final List<BoardItem> unfilled;
  final Money credit;

  /// The next pending box (the one the credit is working towards), if any.
  final BoardItem? next;

  @override
  List<Object?> get props => [filled, unfilled, credit, next];
}
