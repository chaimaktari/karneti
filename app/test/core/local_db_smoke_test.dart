import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/storage/local_db.dart';

void main() {
  test('in-memory SQLite opens and stores millimes exactly', () async {
    final db = LocalDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.localCustomers)
        .insert(
          LocalCustomersCompanion.insert(
            businessId: 'b1',
            id: 'c1',
            name: 'Ahmed',
            balance: 999999999999,
          ),
        );
    final c = await db.select(db.localCustomers).getSingle();
    expect(c.balance, 999999999999);
  });
}
