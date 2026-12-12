import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [
    cust('1', 'Ahmed', '75'),
    cust('2', 'محمد', '99,5'),
    cust('3', 'Salah', '105'),
    cust('4', 'Amira', '0'),
  ];

  testWidgets(
    'UI 08: statuses with text, local FR/AR/Arabizi search, empty result',
    (t) async {
      final h = Harness(customers: seed);
      await h.pump(t, at: '/customers');
      expect(find.text('Reste à payer'), findsOneWidget);
      expect(find.text('Attention : plafond proche'), findsOneWidget);
      expect(find.text('Plafond dépassé'), findsOneWidget);
      expect(find.text('Tout est payé'), findsOneWidget);

      await t.enterText(find.byType(TextField), 'mo7amed');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('محمد'), findsOneWidget);
      expect(find.text('Ahmed'), findsNothing);

      await t.enterText(find.byType(TextField), 'zzz');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Aucun client ne correspond.'), findsOneWidget);
    },
  );

  testWidgets('UI 08 empty list shows the empty state', (t) async {
    await Harness().pump(t, at: '/customers');
    expect(find.text('Aucun client pour l\'instant.'), findsOneWidget);
  });

  testWidgets('UI 11 → tap a name opens the credit entry directly', (t) async {
    final h = Harness(customers: seed);
    await h.pump(t, at: '/pick?mode=credit');
    expect(
      find.text('Touchez un client pour saisir le montant.'),
      findsOneWidget,
    );
    await t.tap(find.text('Ahmed'));
    await t.pumpAndSettle();
    expect(h.location, '/customers/1/credit');
  });

  testWidgets(
    'UI 09 from UI 11: name required, then back into the payment flow',
    (t) async {
      final h = Harness(customers: seed);
      await h.pump(t, at: '/pick?mode=payment');
      await t.tap(find.text('Nouveau client'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ajouter le client'));
      await t.pumpAndSettle();
      expect(find.text('Champ obligatoire'), findsOneWidget);
      expect(h.customers.created, isEmpty);

      await t.enterText(find.byType(TextFormField).first, '  Hamza ');
      await t.tap(find.text('Ajouter le client'));
      await t.pumpAndSettle();
      expect(h.customers.created, hasLength(1));
      expect(h.location, '/customers/${h.customers.created.single}/payment');
    },
  );

  testWidgets('UI 09: server error keeps the form and shows it', (t) async {
    final h = Harness(customers: seed)
      ..customers.failWith = const ApiError(ApiError.network);
    await h.pump(t, at: '/customers/new');
    await t.enterText(find.byType(TextFormField).first, 'Hamza');
    await t.tap(find.text('Ajouter le client'));
    await t.pumpAndSettle();
    expect(
      find.text('Pas de connexion au serveur. Vérifiez Internet.'),
      findsOneWidget,
    );
  });

  testWidgets('UI 10: balance, two actions, archive refused while owing', (
    t,
  ) async {
    final h = Harness(customers: seed);
    await h.pump(t, at: '/customers/1');
    expect(find.text('Il vous doit'), findsOneWidget);
    expect(find.text('Ajouter un crédit'), findsOneWidget);
    expect(find.text('Il a payé'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Archiver le client'));
    await t.pumpAndSettle();
    expect(
      find.text('Archivage possible seulement si tout est payé.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'UI 10: zero-balance customer can be archived after confirmation',
    (t) async {
      final h = Harness(customers: seed);
      await h.pump(t, at: '/customers/4');
      await t.tap(find.byType(PopupMenuButton<String>));
      await t.pumpAndSettle();
      await t.tap(find.text('Archiver le client'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirmer'));
      await t.pumpAndSettle();
      expect(h.customers.items.firstWhere((c) => c.id == '4').archived, isTrue);
    },
  );
}
