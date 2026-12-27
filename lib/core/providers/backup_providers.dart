import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup/backup_repository.dart';
import '../../data/backup/backup_service.dart';
import '../../data/backup/file_picker_gateway.dart';
import '../../data/repositories/entitlement_repository_impl.dart';
import '../../domain/backup/cloud_backup.dart';
import '../../domain/backup/file_gateway.dart';
import '../../domain/premium/entitlement.dart';
import '../../domain/premium/entitlement_service.dart';
import '../database/database_providers.dart';

final fileGatewayProvider = Provider<FileGateway>(
  (_) => const FilePickerGateway(),
);

final backupRepositoryProvider = Provider(
  (ref) => BackupRepository(ref.watch(appDatabaseProvider)),
);

final backupServiceProvider = Provider(
  (ref) => BackupService(ref.watch(backupRepositoryProvider)),
);

/// No store product exists yet, so no purchase can happen in this build.
final purchaseGatewayProvider = Provider<PurchaseGateway>(
  (_) => const NoStorePurchaseGateway(),
);

final entitlementRepositoryProvider = Provider<EntitlementRepository>(
  (ref) => DriftEntitlementRepository(ref.watch(appDatabaseProvider)),
);

final entitlementServiceProvider = Provider(
  (ref) => EntitlementService(
    repository: ref.watch(entitlementRepositoryProvider),
    gateway: ref.watch(purchaseGatewayProvider),
  ),
);

final entitlementProvider = StreamProvider<Entitlement>(
  (ref) => ref.watch(entitlementServiceProvider).watch(),
);

final isPremiumProvider = Provider<bool>(
  (ref) => ref.watch(entitlementProvider).value?.isPremium ?? false,
);

/// Google Drive needs OAuth credentials that do not exist yet.
final cloudAdapterProvider = Provider<CloudBackupAdapter>(
  (_) => const UnconfiguredCloudAdapter('Google Drive'),
);
