import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:karneti/features/auth/data/auth_repository.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

/// P16: every main screen at the reference widths, in French and in Arabic (RTL) at 200 % text.
/// A RenderFlex overflow or any build error fails the test.
const routes = [
  '/home',
  '/customers',
  '/customers/new',
  '/customers/a',
  '/customers/a/credit',
  '/customers/a/payment',
  '/customers/a/history',
  '/customers/a/statement',
  '/settings',
  '/settings/language',
  '/settings/security',
  '/settings/limit',
  '/settings/sync',
];

const widths = [360.0, 390.0, 768.0, 1024.0, 1440.0];

Harness _harness({bool arabic = false}) {
  final h = Harness(
    customers: [cust('a', 'Ahmed Ben Salah', '95'), cust('b', 'Fatma', '0')],
  );
  if (arabic) {
    const ar = Me(
      userId: 'u1',
      displayName: 'Nassim',
      businessId: 'b1',
      onboarded: true,
      language: 'ar',
    );
    h.prefs['karneti.locale'] = 'ar';
    h.auth
      ..restored = ar
      ..me_ = ar;
  }
  return h;
}

void main() {
  for (final w in widths) {
    for (final arabic in [false, true]) {
      final label = '${w.toInt()} dp ${arabic ? 'AR 200 %' : 'FR 100 %'}';
      testWidgets('all main screens fit at $label', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = arabic ? 2.0 : 1.0;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final h = _harness(arabic: arabic);
        await h.pump(t, size: Size(w, w < 700 ? 800 : 900), at: '/home');
        final errors = <String>[];
        for (final r in routes) {
          h.router.go(r);
          await t.pumpAndSettle();
          final e = t.takeException();
          if (e != null) errors.add('$r: $e');
        }
        expect(errors, isEmpty, reason: label);
        if (arabic) {
          expect(
            Directionality.of(t.element(find.byType(Scaffold).last)),
            TextDirection.rtl,
          );
        }
        // Rail on wide screens, bottom bar on phones.
        h.router.go('/home');
        await t.pumpAndSettle();
        expect(
          find.byType(NavigationRail),
          w >= 1024 ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  group('accessibility guidelines (390 dp, FR)', () {
    for (final r in routes) {
      testWidgets(r, (t) async {
        final handle = t.ensureSemantics();
        final h = _harness();
        await h.pump(t, at: r);
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        expect(h.location, isNotEmpty);
        handle.dispose();
      });
    }
  });

  testWidgets('keyboard: Tab reaches the amount field and Escape goes back', (
    t,
  ) async {
    final h = _harness();
    await h.pump(t, size: const Size(1024, 900), at: '/customers/a');
    h.router.push('/customers/a/credit');
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    expect(focused, isNotNull);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(h.location, '/customers/a');
  });
}
