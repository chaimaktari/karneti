import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/auth/data/auth_repository.dart';
import 'package:karneti/features/onboarding/onboarding_screen.dart';
import 'package:karneti/main.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

class FakeOnboarding implements OnboardingRepository {
  FakeOnboarding(this.auth);
  final FakeAuthRepository auth;
  final calls = <String>[];

  @override
  Future<void> complete(String trade, String language) async {
    calls.add('$trade:$language');
    auth.me_ = Me(
      userId: 'u',
      displayName: 'Nassim',
      businessId: 'b',
      onboarded: true,
      trade: trade,
      language: language,
    );
  }
}

void main() {
  const fresh = Me(
    userId: 'u',
    displayName: 'Nassim',
    businessId: 'b',
    onboarded: false,
  );

  Future<(FakeAuthRepository, FakeOnboarding)> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final auth = FakeAuthRepository(restored: fresh, me_: fresh);
    final onb = FakeOnboarding(auth);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          onboardingRepositoryProvider.overrideWithValue(onb),
        ],
        child: const KarnetiApp(),
      ),
    );
    await t.pumpAndSettle();
    return (auth, onb);
  }

  testWidgets(
    'not onboarded: reopens UI 06, requires a trade, then goes home',
    (t) async {
      final (_, onb) = await pump(t);
      expect(find.text('Bienvenue, Nassim !'), findsOneWidget);
      expect(find.text('Épicerie'), findsOneWidget);
      expect(find.text('Quincaillerie'), findsOneWidget);
      await t.tap(find.text('Commencer'));
      await t.pumpAndSettle();
      expect(find.text('Choisissez un métier.'), findsOneWidget);
      expect(onb.calls, isEmpty);

      await t.tap(find.text('Fruits et légumes'));
      await t.tap(find.text('Commencer'));
      await t.pumpAndSettle();
      expect(onb.calls, ['PRODUCE:fr']);
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );

  testWidgets('choosing Arabic flips to RTL before saving', (t) async {
    final (_, onb) = await pump(t);
    await t.tap(find.text('Arabe'));
    await t.pumpAndSettle();
    expect(find.text('مرحبا، Nassim!'), findsOneWidget);
    expect(
      Directionality.of(t.element(find.byType(FilledButton))),
      TextDirection.rtl,
    );
    await t.tap(find.text('عطرية'));
    await t.tap(find.text('ابدا'));
    await t.pumpAndSettle();
    expect(onb.calls, ['GROCERY:ar']);
  });

  testWidgets('a profile in Arabic opens the app in Arabic (new device)', (
    t,
  ) async {
    const arMe = Me(
      userId: 'u',
      displayName: 'N',
      businessId: 'b',
      onboarded: true,
      language: 'ar',
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(restored: arMe, me_: arMe),
          ),
        ],
        child: const KarnetiApp(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('الرئيسية'), findsOneWidget);
  });
}
