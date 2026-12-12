// ignore_for_file: avoid_print
// Manual check for the Web build (not shipped): opens the real local database through
// sqlite3.wasm + drift_worker.js, adds one row per page load and prints how many rows exist.
// A count that grows across reloads proves the browser keeps the data.
import 'package:karneti/core/storage/local_db.dart';
import 'package:drift_flutter/drift_flutter.dart';

Future<void> main() async {
  try {
    await _run();
  } catch (e, s) {
    print('KARNETI_DB error=$e\n$s');
  }
}

Future<void> _run() async {
  final db = LocalDb(
    driftDatabase(
      name: 'karneti-check',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: (r) => print(
          'KARNETI_DB storage=${r.chosenImplementation} missing=${r.missingFeatures}',
        ),
      ),
    ),
  );
  await db.customStatement(
    "insert into sync_meta (business_id, cursor) values (?, 'x')",
    ['load-${DateTime.now().microsecondsSinceEpoch}'],
  );
  final n = await db
      .customSelect('select count(*) c from sync_meta')
      .map((r) => r.read<int>('c'))
      .getSingle();
  print('KARNETI_DB rows=$n');
}
