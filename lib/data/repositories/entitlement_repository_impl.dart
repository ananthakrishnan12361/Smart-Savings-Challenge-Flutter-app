import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/premium/entitlement.dart';
import '../../domain/premium/entitlement_service.dart';

class DriftEntitlementRepository implements EntitlementRepository {
  DriftEntitlementRepository(this._db);
  final AppDatabase _db;

  Entitlement _map(EntitlementRow? r) => r == null
      ? const Entitlement()
      : Entitlement(
          state: PremiumState.values.firstWhere(
            (s) => s.name == r.state,
            orElse: () => PremiumState.unknown,
          ),
          source: r.source,
          lastVerifiedAt: r.lastVerifiedAt,
        );

  SimpleSelectStatement<$EntitlementsTable, EntitlementRow> get _q =>
      _db.select(_db.entitlements)
        ..where((t) => t.key.equals(EntitlementService.productKey));

  @override
  Future<Entitlement> get() async => _map(await _q.getSingleOrNull());

  @override
  Stream<Entitlement> watch() => _q.watchSingleOrNull().map(_map);

  @override
  Future<void> save(Entitlement e) => _db
      .into(_db.entitlements)
      .insertOnConflictUpdate(
        EntitlementsCompanion.insert(
          key: EntitlementService.productKey,
          state: e.state.name,
          source: Value(e.source),
          lastVerifiedAt: Value(e.lastVerifiedAt),
        ),
      );
}
