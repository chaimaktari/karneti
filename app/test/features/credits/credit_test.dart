import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/features/business/business_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [
    cust('a', 'Ahmed', '75'),
    cust('m', 'Mohamed', '99,5'),
    cust('s', 'Salah', '105'),
  ];

  Future<(Harness, FakeLedgerRepository)> open(
    WidgetTester t,
    String id, {
    bool limit = true,
  }) async {
    final h = Harness(customers: seed);
    final ledger = h.ledger;
    ledger.balanceOf = (id) =>
        h.customers.items.firstWhere((c) => c.id == id).balance;
    if (!limit) {
      h.business.profile = BusinessProfile(
        trade: 'GROCERY',
        language: 'fr',
        limitEnabled: false,
        limitAmount: limit100,
        version: 1,
      );
    }
    await h.pump(t, size: const Size(390, 1200), at: '/customers/$id/credit');
    return (h, ledger);
  }

  Finder save() => find.widgetWithText(FilledButton, 'Enregistrer le crédit');

  test('LimitCheck mirrors the server rule', () {
    final p = BusinessProfile(
      trade: 'GROCERY',
      language: 'fr',
      limitEnabled: true,
      limitAmount: limit100,
      version: 1,
    );
    CreditCheck r(String bal, String amt) =>
        LimitCheck.of(p, Money.parse(bal), Money.parse(amt)).result;
    expect(r('89', '0'), CreditCheck.ok);
    expect(r('75', '15'), CreditCheck.near); // 90 → alert
    expect(r('99,5', '0,5'), CreditCheck.reachesLimit);
    expect(r('99,5', '4,5'), CreditCheck.blocked);
    expect(r('99,5', '5,5'), CreditCheck.blocked);
    expect(r('100', '0,001'), CreditCheck.blocked);
    expect(r('105', '1'), CreditCheck.blocked);
    expect(
      LimitCheck.of(p, Money.parse('105'), Money.zero).maxAllowed,
      Money.zero,
    );
  });

  testWidgets('UI 13 → 18: 75 + 20 = 95, note kept, done screen', (t) async {
    final (h, ledger) = await open(t, 'a');
    expect(find.text('Ahmed'), findsOneWidget);
    expect(tester(t).widget<FilledButton>(save()).onPressed, isNull);
    // Note first: typing the amount inserts the limit hint and shifts the layout.
    await t.enterText(find.byType(TextField).at(1), '2 kg de tomates, 3 pains');
    await t.enterText(find.byType(TextField).at(0), '20');
    await t.pump();
    expect(find.text('95,000 DT'), findsOneWidget);
    await t.tap(save());
    await t.pumpAndSettle();
    expect(ledger.ops.single, endsWith(':20.000:2 kg de tomates, 3 pains'));
    expect(find.text('Crédit ajouté !'), findsOneWidget);
    expect(find.text('Ahmed vous doit maintenant 95,000 DT.'), findsOneWidget);
    expect(
      h.customers.items.first.balance,
      Money.parse('75'),
      reason: 'cache updated via notifier, repo untouched',
    );
  });

  testWidgets('UI 39: 99,500 + 0,500 reaches the limit (allowed, ochre)', (
    t,
  ) async {
    await open(t, 'm');
    expect(find.text('Il peut encore prendre 0,500 DT'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '0,5');
    await t.pump();
    expect(find.textContaining('Le plafond sera atteint.'), findsOneWidget);
    expect(tester(t).widget<FilledButton>(save()).onPressed, isNotNull);
  });

  testWidgets('UI 40: 99,500 + 5,500 blocked, red, with "Il a payé"', (
    t,
  ) async {
    final (_, ledger) = await open(t, 'm');
    await t.enterText(find.byType(TextField).first, '5,5');
    await t.pump();
    expect(find.text('105,000 DT'), findsOneWidget);
    expect(
      find.text(
        'Crédit bloqué : maximum 100,000 DT. Vous pouvez ajouter 0,500 DT au plus.',
      ),
      findsOneWidget,
    );
    expect(tester(t).widget<FilledButton>(save()).onPressed, isNull);
    expect(find.widgetWithText(OutlinedButton, 'Il a payé'), findsOneWidget);
    expect(ledger.ops, isEmpty);
  });

  testWidgets(
    'existing 105 balance is blocked for any amount; disabled limit lets it through',
    (t) async {
      await open(t, 's');
      await t.enterText(find.byType(TextField).first, '1');
      await t.pump();
      expect(tester(t).widget<FilledButton>(save()).onPressed, isNull);
    },
  );

  testWidgets('limit disabled: no warning, credit allowed', (t) async {
    await open(t, 's', limit: false);
    await t.enterText(find.byType(TextField).first, '1');
    await t.pump();
    expect(find.byIcon(Icons.block), findsNothing);
    expect(tester(t).widget<FilledButton>(save()).onPressed, isNotNull);
  });

  testWidgets('network error: retry reuses the same operation id', (t) async {
    final (_, ledger) = await open(t, 'a');
    ledger.failWith = const ApiError(ApiError.network);
    await t.enterText(find.byType(TextField).first, '20');
    await t.pump();
    await t.tap(save());
    await t.pumpAndSettle();
    expect(
      find.text('Pas de connexion au serveur. Vérifiez Internet.'),
      findsOneWidget,
    );
    ledger.failWith = null;
    await t.tap(save());
    await t.pumpAndSettle();
    final ids = ledger.ops.map((o) => o.split(':')[1]).toSet();
    expect(ledger.ops, hasLength(2));
    expect(ids, hasLength(1));
  });

  testWidgets('server refusal shows maxAllowed from the 409', (t) async {
    final (_, ledger) = await open(t, 'a');
    ledger.failWith = const ApiError(
      'CREDIT_LIMIT_EXCEEDED',
      status: 409,
      data: {'balance': '99.000', 'limit': '100.000', 'maxAllowed': '1.000'},
    );
    await t.enterText(find.byType(TextField).first, '20');
    await t.pump();
    await t.tap(save());
    await t.pumpAndSettle();
    expect(
      find.textContaining('Vous pouvez ajouter 1,000 DT au plus.'),
      findsWidgets,
    );
  });

  testWidgets('UI 38: lowering the limit warns with the count, then saves', (
    t,
  ) async {
    final h = Harness(customers: seed);
    await h.pump(t, size: const Size(390, 1000), at: '/settings/limit');
    expect(
      find.text(
        'Alerte automatique à partir de 90 % (90,000 DT).\nAu-delà du plafond, aucun nouveau crédit ne peut être ajouté.',
      ),
      findsOneWidget,
    );
    await t.enterText(find.byType(TextField), '80');
    await t.pump();
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('2 client(s) dépassent déjà ce plafond'),
      findsOneWidget,
    );
    await t.tap(find.text('Confirmer'));
    await t.pumpAndSettle();
    expect(h.business.updates.single, 'true:80.000:null');
  });
}

WidgetTester tester(WidgetTester t) => t;
