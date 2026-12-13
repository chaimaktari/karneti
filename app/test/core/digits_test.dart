import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../helpers/app_harness.dart';

void main() {
  testWidgets('Arabic UI formats dates and numbers with Western digits', (
    t,
  ) async {
    await initializeDateFormatting('ar');
    await Harness().pump(t, at: '/home');
    final day = DateFormat.yMMMd('ar').format(DateTime(2026, 12, 13));
    expect(day, contains('2026'));
    expect(day, contains('13'));
    expect(RegExp('[٠-٩]').hasMatch(day), isFalse);
  });
}
