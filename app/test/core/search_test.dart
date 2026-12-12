import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/search/search_normalizer.dart';

/// Same vectors as backend SearchNormalizerTest.
void main() {
  test('fold', () {
    expect(fold('Éloïse'), 'eloise');
    expect(fold('  AHMED   Ben  '), 'ahmed ben');
    expect(fold('أحمد'), 'احمد');
    expect(fold('فاطمة'), 'فاطمه');
    expect(fold('مُحَمَّد'), 'محمد');
    expect(fold('٢٠١٢٣'), '20123');
  });

  test('Latin, Arabizi and Arabic share a skeleton', () {
    for (final (latin, arabic) in [
      ('Mohamed', 'محمد'),
      ('Mo7amed', 'محمد'),
      ('Ahmed', 'أحمد'),
      ('Chaima', 'شيماء'),
      ('Salah', 'صالح'),
      ('Hamza', 'حمزة'),
    ]) {
      expect(skeleton(fold(latin)), skeleton(fold(arabic)), reason: latin);
    }
  });

  test('matches name, skeleton and phone', () {
    expect(customerMatches('mo7a', 'محمد', null), isTrue);
    expect(customerMatches('eloise', 'Éloïse', null), isTrue);
    expect(customerMatches('98765', 'Amira', '98 765 432'), isTrue);
    expect(customerMatches('zzz', 'Amira', null), isFalse);
    expect(customerMatches('', 'Amira', null), isTrue);
  });
}
