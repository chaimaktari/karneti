import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'local_db.g.dart';

/// Every row carries the business it belongs to: two accounts on one device never mix.
/// Money is stored as integer millimes (exact, never a double).

/// Last known server state of a customer; [balance] is the confirmed balance.
class LocalCustomers extends Table {
  TextColumn get businessId => text()();
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get note => text().nullable()();
  IntColumn get balance => integer()();
  IntColumn get version => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Created on this device, not yet accepted by the server.
  BoolColumn get localOnly => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {businessId, id};
}

/// Confirmed ledger entries (server copies). Pending operations live only in [Outbox].
class LocalEntries extends Table {
  TextColumn get businessId => text()();
  TextColumn get id => text()();
  TextColumn get customerId => text()();
  TextColumn get type => text()(); // CREDIT | PAYMENT | REVERSAL
  IntColumn get amount => integer()();
  IntColumn get balanceAfter => integer().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get reason => text().nullable()();
  TextColumn get originalEntryId => text().nullable()();
  TextColumn get reversedBy => text().nullable()();
  TextColumn get voiceId => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get recordedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {businessId, id};
}

/// Operations written offline, replayed in [seq] order with their own UUID (idempotent).
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get businessId => text()();
  TextColumn get opId => text().unique()();
  TextColumn get kind => text()(); // customer | credit | payment
  TextColumn get customerId => text()();
  IntColumn get amount => integer().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get voiceId => text().nullable()();
  TextColumn get name => text().nullable()();
  TextColumn get phone => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get state =>
      text().withDefault(const Constant('pending'))(); // pending | rejected
  TextColumn get errorCode => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  /// kind 'voice' (v2): the credit operation this offline recording belongs to.
  TextColumn get entryOpId => text().nullable()();
}

/// Business profile copy: read-only while offline (V1 choice).
class LocalSettings extends Table {
  TextColumn get businessId => text()();
  TextColumn get json => text()();
  DateTimeColumn get savedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {businessId};
}

/// Recorded audio waiting for the network (UI 41); kept in the app's private database.
class VoiceQueue extends Table {
  TextColumn get businessId => text()();
  TextColumn get clientVoiceId => text()();
  TextColumn get customerId => text()();
  BlobColumn get audio => blob()();
  IntColumn get durationMs => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {clientVoiceId};
}

/// Pull position per business (v2); opaque server cursor.
class SyncMeta extends Table {
  TextColumn get businessId => text()();
  TextColumn get cursor => text()();

  @override
  Set<Column> get primaryKey => {businessId};
}

@DriftDatabase(
  tables: [
    LocalCustomers,
    LocalEntries,
    Outbox,
    LocalSettings,
    VoiceQueue,
    SyncMeta,
  ],
)
class LocalDb extends _$LocalDb {
  LocalDb(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // Future versions: add steps here (from, to); never drop a table holding Outbox rows.
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(outbox, outbox.entryOpId);
        await m.createTable(syncMeta);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

/// Native: one SQLite file in the app's private support directory.
/// Web: SQLite compiled to WebAssembly (web/sqlite3.wasm, release sqlite3-3.9.3) run by the Drift
/// worker (web/drift_worker.js, drift 2.36.0), stored in OPFS or IndexedDB (docs/OFFLINE.md).
final localDbProvider = Provider<LocalDb?>((ref) {
  final db = LocalDb(
    driftDatabase(
      name: 'karneti',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    ),
  );
  ref.onDispose(db.close);
  return db;
});
