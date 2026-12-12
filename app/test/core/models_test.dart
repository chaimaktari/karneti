import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/domain/models.dart';

void main() {
  test('LedgerEntry DTO parses string amounts and signs delta', () {
    final e = LedgerEntry.fromJson({
      'id': 'a',
      'customerId': 'c',
      'type': 'PAYMENT',
      'amount': '20.000',
      'occurredAt': '2026-12-11T09:41:00Z',
    });
    expect(e.type, EntryType.payment);
    expect(e.deltaMillimes, -20000);
    expect(
      () => LedgerEntry.fromJson({
        'id': 'a',
        'customerId': 'c',
        'type': 'CREDIT',
        'amount': 20.0,
        'occurredAt': '2026-12-11T09:41:00Z',
      }),
      throwsA(isA<TypeError>()),
    );
  });

  test('Customer DTO defaults balance to zero', () {
    final c = Customer.fromJson({'id': 'x', 'name': 'Ahmed'});
    expect(c.balance.millimes, 0);
  });
}
