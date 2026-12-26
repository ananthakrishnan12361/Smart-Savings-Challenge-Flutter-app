import '../entities/savings_board.dart';

abstract interface class BoardRepository {
  /// Creates a board and all of its items in one transaction.
  Future<SavingsBoard> createBoard(SavingsBoard board, List<BoardItem> items);
  Future<SavingsBoard?> boardForChallenge(String challengeId);
  Stream<List<BoardItem>> watchItems(String boardId);
  Stream<BoardProgress> watchProgress(String boardId);
}
