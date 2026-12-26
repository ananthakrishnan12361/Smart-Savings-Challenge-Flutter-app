import 'package:drift_flutter/drift_flutter.dart';

import 'app_database.dart';

/// Opens the on-device SQLite database (file on mobile/desktop, IndexedDB on web).
AppDatabase openAppDatabase() => AppDatabase(
      driftDatabase(
        name: 'smart_savings',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      ),
    );
