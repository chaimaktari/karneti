import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fakes.dart';

void main() {
  testWidgets('restored session lands on the three-tab shell', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(restored: testMe),
          ),
        ],
        child: const KarnetiApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
    await tester.tap(find.text('Réglages'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
  });
}
