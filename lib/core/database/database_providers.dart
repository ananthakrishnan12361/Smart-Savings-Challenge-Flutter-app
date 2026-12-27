import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/board_repository_impl.dart';
import '../../data/repositories/challenge_repository_impl.dart';
import '../../data/repositories/ledger_repository_impl.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/repositories/board_repository.dart';
import '../../domain/repositories/challenge_repository.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import 'app_database.dart';
import 'connection.dart';

/// Single database instance for the app. Tests override this with an in-memory DB.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = openAppDatabase();
  ref.onDispose(db.close);
  return db;
});

final challengeRepositoryProvider = Provider<ChallengeRepository>(
  (ref) => DriftChallengeRepository(ref.watch(appDatabaseProvider)),
);
final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => DriftLedgerRepository(ref.watch(appDatabaseProvider)),
);
final boardRepositoryProvider = Provider<BoardRepository>(
  (ref) => DriftBoardRepository(ref.watch(appDatabaseProvider)),
);
final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => DriftSettingsRepository(ref.watch(appDatabaseProvider)),
);
