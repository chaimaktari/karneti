import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/features/business/business_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [
    cust('a', 'Ahmed', '75'),
    cust('m', 'Mohamed', '99,5'),
    cust('s', 'Salah', '105'),
    cust('z', 'Amira', '0'),
  ];

  testWidgets('UI 07: exact total, debtors and colored statuses', (t) async {
    final h = Harness(customers: seed);
    await h.pump(t, size: const Size(390, 1200), at: '/home');
    expect(find.text('Mes clients me doivent'), findsOneWidget);
    expect(find.text('279,500 DT'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('clients avec crédit'), findsOneWidget);
    expect(find.bySemanticsLabel('3 clients ont un crédit'), findsOneWidget);
    expect(find.text('Reste à payer'), findsOneWidget);
    expect(find.text('Attention : plafond proche'), findsOneWidget);
    expect(find.text('Plafond dépassé'), findsOneWidget);
    expect(find.text('Tout est payé'), findsOneWidget);
    await t.tap(find.text('Ajouter un crédit'));
    await t.pumpAndSettle();
    expect(h.location, '/pick');
    expect(find.text('Choisir un client'), findsWidgets);
  });

  testWidgets('limit disabled: nobody is flagged', (t) async {
    final h = Harness(customers: seed);
    h.business.profile = BusinessProfile(
      trade: 'GROCERY',
      language: 'fr',
      limitEnabled: false,
      limitAmount: limit100,
      version: 1,
    );
    await h.pump(t, size: const Size(390, 1200), at: '/home');
    expect(find.text('Reste à payer'), findsNWidgets(3));
    expect(find.text('Plafond dépassé'), findsNothing);
    expect(find.text('Attention : plafond proche'), findsNothing);
  });

  testWidgets('zero customer: first-customer CTA', (t) async {
    final h = Harness();
    await h.pump(t, at: '/home');
    expect(find.text('0,000 DT'), findsOneWidget);
    expect(find.bySemanticsLabel('Aucun client n’a de crédit'), findsOneWidget);
    expect(find.text('Ajouter un crédit'), findsNothing);
    await t.tap(find.text('Ajouter mon premier client'));
    await t.pumpAndSettle();
    expect(h.location, '/customers/new');
  });

  testWidgets('a payment refreshes the home totals and unblocks', (t) async {
    final h = Harness(customers: seed);
    h.ledger.balanceOf = (id) =>
        h.customers.items.firstWhere((c) => c.id == id).balance;
    await h.pump(t, size: const Size(390, 1200), at: '/home');
    final before = h.dashboard.loads;
    // The server applies the payment; the fake dashboard reads the repository.
    h.customers.items[2] = cust('s', 'Salah', '99');
    h.router.go('/customers/s/payment');
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '6');
    await t.pump();
    await t.tap(find.text('Confirmer le paiement'));
    await t.pumpAndSettle();
    h.router.go('/home');
    await t.pumpAndSettle();
    expect(h.dashboard.loads, greaterThan(before));
    expect(find.text('273,500 DT'), findsOneWidget);
    expect(find.text('Plafond dépassé'), findsNothing);
    expect(find.text('Attention : plafond proche'), findsNWidgets(2));
  });
}
