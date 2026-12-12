import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/features/credits/presentation/payment_screens.dart';
import 'package:karneti/features/customers/data/customers_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [
    cust('a', 'Ahmed', '75'),
    cust('s', 'Salah', '105'),
    cust('z', 'Zied', '0'),
  ];

  Future<Harness> open(WidgetTester t, String at, {Size? size}) async {
    final h = Harness(customers: seed);
    h.ledger.balanceOf = (id) =>
        h.customers.items.firstWhere((c) => c.id == id).balance;
    await h.pump(t, size: size ?? const Size(390, 1200), at: at);
    return h;
  }

  Finder confirm() =>
      find.widgetWithText(FilledButton, 'Confirmer le paiement');

  testWidgets('UI 19 → 20: 75 − 20 = 55', (t) async {
    final h = await open(t, '/customers/a/payment');
    expect(find.text('Tout régler : 75,000 DT'), findsOneWidget);
    await t.enterText(find.byType(TextField), '20');
    await t.pump();
    expect(find.text('55,000 DT'), findsOneWidget);
    await t.tap(confirm());
    await t.pumpAndSettle();
    expect(h.ledger.ops.single, startsWith('pay:a:'));
    expect(h.ledger.ops.single, endsWith(':20.000'));
    expect(find.text('Paiement enregistré'), findsOneWidget);
    expect(find.text('Ahmed vous doit maintenant 55,000 DT.'), findsOneWidget);
    expect(find.text('Partager le reçu'), findsOneWidget);
  });

  testWidgets('settle all brings the balance to zero', (t) async {
    final h = await open(t, '/customers/a/payment');
    await t.tap(find.text('Tout régler : 75,000 DT'));
    await t.pump();
    expect(find.text('0,000 DT'), findsOneWidget);
    await t.tap(confirm());
    await t.pumpAndSettle();
    expect(h.ledger.ops.single, endsWith(':75.000'));
    expect(find.text('Ahmed vous doit maintenant 0,000 DT.'), findsOneWidget);
  });

  testWidgets('payment above the balance is refused locally', (t) async {
    final h = await open(t, '/customers/a/payment');
    await t.enterText(find.byType(TextField), '75,001');
    await t.pump();
    expect(
      find.text('Le paiement dépasse ce qu’il doit (75,000 DT).'),
      findsOneWidget,
    );
    expect(t.widget<ButtonStyleButton>(confirm()).onPressed, isNull);
    expect(h.ledger.ops, isEmpty);
  });

  testWidgets('nothing to pay when the balance is zero', (t) async {
    await open(t, '/customers/z/payment');
    expect(find.text('Ce client ne doit rien.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('blocked customer can still pay: 105 − 6 = 99', (t) async {
    final h = await open(t, '/customers/s');
    await t.tap(find.text('Il a payé'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '6');
    await t.pump();
    await t.tap(confirm());
    await t.pumpAndSettle();
    expect(find.text('Salah vous doit maintenant 99,000 DT.'), findsOneWidget);
    expect(
      h.container
          .read(customersProvider)
          .value!
          .firstWhere((c) => c.id == 's')
          .balance,
      Money.parse('99'),
    );
  });

  testWidgets('UI 21: history newest first, signed, paged', (t) async {
    final h = Harness(customers: seed);
    final l = h.ledger
      ..pageSize = 2
      ..balanceOf = (_) => Money.parse('100');
    await l.credit('a', 'o1', Money.parse('80'), note: 'Achats du jour');
    await l.payment('a', 'o2', Money.parse('20'));
    await l.credit('a', 'o3', Money.parse('15'));
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/history');
    expect(find.text('Historique de Ahmed'), findsOneWidget);
    expect(find.text('+15,000 DT'), findsOneWidget);
    expect(find.text('−20,000 DT'), findsOneWidget);
    expect(find.text('+80,000 DT'), findsNothing);
    await t.tap(find.text('Afficher plus'));
    await t.pumpAndSettle();
    expect(find.text('+80,000 DT'), findsOneWidget);
    expect(find.textContaining('Achats du jour'), findsOneWidget);
    expect(find.text('Afficher plus'), findsNothing);
    final order = find
        .byType(EntryTile)
        .evaluate()
        .map((e) => (e.widget as EntryTile).entry.id)
        .toList();
    expect(order, ['e3', 'e2', 'e1']);
  });

  testWidgets('UI 10 shows recent operations and opens the detail', (t) async {
    final h = Harness(customers: seed);
    await h.ledger.credit('a', 'o1', Money.parse('20'), note: 'Tomates');
    await h.pump(t, size: const Size(390, 1400), at: '/customers/a');
    expect(find.text('+20,000 DT'), findsOneWidget);
    await t.tap(find.text('Achat à crédit'));
    await t.pumpAndSettle();
    expect(h.location, '/customers/a/entries/e1');
    expect(find.text('Détail de l’achat'), findsOneWidget);
    expect(find.text('Tomates'), findsOneWidget);
  });

  testWidgets('UI 22 → 24: correction needs a reason, then marks the credit', (
    t,
  ) async {
    final h = Harness(customers: seed);
    h.ledger.balanceOf = (id) =>
        h.customers.items.firstWhere((c) => c.id == id).balance;
    await h.ledger.credit('a', 'o1', Money.parse('20'));
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/entries/e1');
    await t.tap(find.text('Signaler une erreur'));
    await t.pumpAndSettle();
    expect(find.text('Crédit concerné'), findsOneWidget);
    expect(
      find.textContaining('Le crédit initial reste dans l’historique'),
      findsOneWidget,
    );
    await t.tap(find.text('Confirmer la correction'));
    await t.pump();
    expect(find.text('Indiquez la raison de la correction.'), findsOneWidget);
    expect(h.ledger.ops.length, 1);
    await t.enterText(find.byType(TextField), 'Mauvais montant');
    await t.tap(find.text('Confirmer la correction'));
    await t.pumpAndSettle();
    expect(h.ledger.ops.last, 'reverse:e1:Mauvais montant');
    expect(h.location, '/customers/a/entries/e1');
    expect(find.text('Corrigé'), findsOneWidget);
    expect(find.text('Signaler une erreur'), findsNothing);
    final c = h.container
        .read(customersProvider)
        .value!
        .firstWhere((c) => c.id == 'a');
    expect(c.balance, Money.parse('55'));
  });

  test('entry json keeps server and client dates apart', () {
    final e = LedgerEntry.fromJson({
      'id': 'x',
      'customerId': 'a',
      'type': 'REVERSAL',
      'amount': '20.000',
      'balanceAfter': '55.000',
      'occurredAt': '2026-12-11T09:41:00Z',
      'recordedAt': '2026-12-11T09:45:00Z',
      'originalEntryId': 'y',
      'reason': 'Erreur',
      'reversedBy': null,
    });
    expect(e.deltaMillimes, -20000);
    expect(e.balanceAfter, Money.parse('55'));
    expect(e.recordedAt!.difference(e.occurredAt).inMinutes, 4);
  });
}
