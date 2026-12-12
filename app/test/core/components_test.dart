import 'package:karneti/core/money/money.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/l10n/gen/app_localizations.dart';
import 'package:karneti/core/locale/locale_provider.dart';
import 'package:karneti/core/router/app_router.dart';
import 'package:karneti/core/theme/app_theme.dart';
import 'package:karneti/core/ui/components.dart';
import 'package:karneti/core/ui/design_preview.dart';
import 'package:karneti/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:karneti/features/auth/auth_controller.dart';

import '../helpers/fakes.dart';

Widget wrap(
  Widget child, {
  Locale locale = const Locale('fr'),
  double textScale = 1,
}) => MaterialApp(
  theme: buildTheme(arabic: locale.languageCode == 'ar'),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (c, w) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)),
    child: w!,
  ),
  home: child,
);

Future<void> setSize(WidgetTester t, double w, [double h = 900]) async {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('bottom bar under 840 dp, rail from 840 dp', (t) async {
    await setSize(t, 390);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: KarnetiApp(router: buildRouter()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await setSize(t, 1024);
    await t.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    await t.tap(find.text('Clients'));
    await t.pumpAndSettle();
    expect(
      t.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      1,
    );
  });

  testWidgets('Arabic switches to RTL', (t) async {
    await setSize(t, 390);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
    );
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).set(const Locale('ar'));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: KarnetiApp(router: buildRouter()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('الحرفاء'), findsOneWidget);
    expect(
      Directionality.of(t.element(find.byType(NavigationBar))),
      TextDirection.rtl,
    );
  });

  for (final locale in const [Locale('fr'), Locale('ar')]) {
    testWidgets(
      'preview ${locale.languageCode}: 48 dp targets, contrast, 200% text no overflow',
      (t) async {
        await setSize(t, 360, 2400);
        final handle = t.ensureSemantics();
        await t.pumpWidget(wrap(const DesignPreview(), locale: locale));
        await t.pumpAndSettle();
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));

        await t.pumpWidget(
          wrap(const DesignPreview(), locale: locale, textScale: 2),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        handle.dispose();
      },
    );
  }

  testWidgets('MoneyInput reports parse errors', (t) async {
    Money? last;
    await t.pumpWidget(
      wrap(
        Scaffold(
          body: MoneyInput(label: 'Montant', onChanged: (v) => last = v),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), '20,5');
    expect(last?.millimes, 20500);
    await t.enterText(find.byType(TextField), '1,2345');
    await t.pump();
    expect(last, isNull);
    expect(find.text('Trois décimales au maximum'), findsOneWidget);
  });

  testWidgets('ConfirmDialog resolves false on cancel', (t) async {
    bool? result;
    await t.pumpWidget(
      wrap(
        Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  result = await showConfirmDialog(c, title: 'T', message: 'M'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(result, isFalse);
  });
}
