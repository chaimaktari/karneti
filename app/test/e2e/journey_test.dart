import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/auth/data/auth_repository.dart';
import 'package:karneti/features/onboarding/onboarding_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

/// P17: the whole V1 journey in one run, through the real screens and router (fake server).
/// signup → onboarding → customer → credit 75 → credit 20 (95) → payment 20 (75) → history → logout.
class _Onboarding implements OnboardingRepository {
  _Onboarding(this.auth);
  final FakeAuthRepository Function() auth;

  @override
  Future<void> complete(String trade, String language) async {
    auth().me_ = Me(
      userId: 'u1',
      displayName: 'Nassim',
      businessId: 'b1',
      onboarded: true,
      trade: trade,
      language: language,
    );
  }
}

void main() {
  testWidgets('complete journey with exact money', (t) async {
    const fresh = Me(
      userId: 'u1',
      displayName: 'Nassim',
      businessId: 'b1',
      onboarded: false,
    );
    late final Harness h;
    h = Harness(
      customers: [],
      extra: [
        onboardingRepositoryProvider.overrideWithValue(
          _Onboarding(() => h.auth),
        ),
      ],
    );
    h.auth
      ..restored = null
      ..me_ = fresh;
    final balances = <String, Money>{};
    h.ledger.balanceOf = (id) => balances[id] ?? Money.zero;
    await h.pump(t, size: const Size(390, 1000));

    // Signup (UI 03) → onboarding (UI 06).
    await t.tap(find.text('Créer un compte'));
    await t.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), 'Nassim');
    await t.enterText(fields.at(1), 'nassim@example.test');
    await t.enterText(fields.at(2), 'motdepasse1');
    await t.enterText(fields.at(3), 'motdepasse1');
    await t.tap(find.text('Créer mon compte'));
    await t.pumpAndSettle();
    expect(find.text('Bienvenue, Nassim !'), findsOneWidget);
    await t.tap(find.text('Épicerie'));
    await t.tap(find.text('Commencer'));
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    // New customer (UI 09) straight into a credit (UI 11 → 13, no screen in between).
    h.router.go('/customers/new?then=credit');
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Ahmed');
    await t.tap(find.text('Ajouter le client'));
    await t.pumpAndSettle();
    final id = h.customers.created.single;
    expect(h.location, '/customers/$id/credit');

    Future<void> credit(String amount, String note) async {
      await t.enterText(find.byType(TextField).at(1), note);
      await t.enterText(find.byType(TextField).at(0), amount);
      await t.pump();
      await t.tap(find.widgetWithText(FilledButton, 'Enregistrer le crédit'));
      await t.pumpAndSettle();
      balances[id] = h.ledger.entries.last.balanceAfter!;
    }

    await credit('75', 'courses de la semaine');
    expect(find.text('Ahmed vous doit maintenant 75,000 DT.'), findsOneWidget);
    h.router.go('/customers/$id/credit');
    await t.pumpAndSettle();
    await credit('20', '2 kg de tomates, 3 pains');
    expect(find.text('Ahmed vous doit maintenant 95,000 DT.'), findsOneWidget);

    // Payment (UI 19 → 20).
    h.router.go('/customers/$id/payment');
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '20');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Confirmer le paiement'));
    await t.pumpAndSettle();
    balances[id] = h.ledger.entries.last.balanceAfter!;
    expect(find.text('Ahmed vous doit maintenant 75,000 DT.'), findsOneWidget);
    expect(h.ledger.ops, hasLength(3));
    expect(
      h.ledger.ops[0],
      allOf(startsWith('$id:'), endsWith(':75.000:courses de la semaine')),
    );
    expect(h.ledger.ops[1], endsWith(':20.000:2 kg de tomates, 3 pains'));
    expect(h.ledger.ops[2], allOf(startsWith('pay:$id:'), endsWith(':20.000')));
    expect(balances[id], Money.parse('75'));

    // History (UI 21): three lines, newest first.
    h.router.go('/customers/$id/history');
    await t.pumpAndSettle();
    expect(find.text('Argent reçu'), findsOneWidget);
    expect(find.text('Achat à crédit'), findsNWidgets(2));

    // Logout (UI 34 → 35).
    h.router.go('/settings');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Se déconnecter'), 200);
    await t.tap(find.text('Se déconnecter'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(h.container.read(authProvider), isA<SignedOut>());
    expect(find.text('À bientôt !'), findsOneWidget);
  });
}
