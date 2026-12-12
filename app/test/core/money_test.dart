import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/money/money.dart';

void main() {
  int mm(String s) => Money.parse(s).millimes;

  test('parses FR/EN separators, spaces and Arabic-Indic digits', () {
    expect(mm('20'), 20000);
    expect(mm('20,5'), 20500);
    expect(mm('20.500'), 20500);
    expect(mm('0,001'), 1);
    expect(mm('99,500'), 99500);
    expect(mm('100.000'), 100000);
    expect(mm('1 250,500'), 1250500);
    expect(mm('١٢٫٥'), 12500);
    expect(mm('۱۰۰'), 100000);
  });

  test('rejects negatives, >3 decimals, overflow, garbage', () {
    for (final bad in [
      '-1',
      '1,2345',
      '1e3',
      '',
      'abc',
      '1,2,3',
      '1000000000',
    ]) {
      expect(
        () => Money.parse(bad),
        throwsA(isA<MoneyFormatException>()),
        reason: bad,
      );
    }
    expect(Money.parse('999999999,999').millimes, Money.maxMillimes);
    expect(
      () => Money.parse('1,2345'),
      throwsA(
        predicate(
          (e) => (e as MoneyFormatException).code == 'too_many_decimals',
        ),
      ),
    );
  });

  test('JSON is a 3-decimal string, strict on input', () {
    expect(Money.parse('20').toJson(), '20.000');
    expect(Money.parse('0,001').toJson(), '0.001');
    expect(Money.fromJson('99.500').millimes, 99500);
    expect(() => Money.fromJson('99.5'), throwsA(isA<MoneyFormatException>()));
    expect(
      () => Money.fromJson('99,500'),
      throwsA(isA<MoneyFormatException>()),
    );
  });

  test('format groups thousands with 3 decimals', () {
    expect(Money.parse('1250,5').format(), '1 250,500');
    expect(Money.zero.format(), '0,000');
  });

  test('exact arithmetic, limit examples', () {
    expect(Money.parse('75') + Money.parse('20'), Money.parse('95'));
    expect(Money.parse('99,5') + Money.parse('0,5'), Money.parse('100'));
    expect(
      Money.parse('99,5') + Money.parse('4,5') > Money.parse('100'),
      isTrue,
    );
    expect(
      () => Money.zero - Money.parse('0,001'),
      throwsA(isA<MoneyFormatException>()),
    );
  });
}
