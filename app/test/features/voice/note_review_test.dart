import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/l10n/gen/app_localizations.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/core/theme/app_theme.dart';
import 'package:karneti/core/ui/components.dart';
import 'package:karneti/features/voice/data/extraction_repository.dart';
import 'package:karneti/features/voice/presentation/note_review_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

class FakeExtraction implements ExtractionRepository {
  final texts = <String>[];
  ApiError? failWith;

  @override
  Future<List<DetectedItem>> extract(String text) async {
    texts.add(text);
    if (failWith != null) throw failWith!;
    return [
      const DetectedItem(
        source: 'zouz kilo tmatem',
        productId: 'tomato',
        nameFr: 'Tomates',
        nameAr: 'طماطم',
        quantity: '2',
        unit: 'kg',
        needsReview: false,
      ),
      const DetectedItem(
        source: 'thletha khobz',
        productId: 'bread',
        nameFr: 'Pain',
        nameAr: 'خبز',
        quantity: '3',
        needsReview: false,
      ),
      const DetectedItem(
        source: 'tomate',
        productId: 'tomato',
        nameFr: 'Tomates',
      ),
      if (text.contains('karmous'))
        const DetectedItem(
          source: 'zouz kilo karmous',
          quantity: '2',
          unit: 'kg',
        ),
    ];
  }
}

void main() {
  test('parseQuantity keeps exact decimals', () {
    expect(parseQuantity('2'), '2');
    expect(parseQuantity('1,5'), '1.5');
    expect(parseQuantity('0.250'), '0.25');
    expect(parseQuantity('0'), isNull);
    expect(parseQuantity('1,2345'), isNull);
    expect(parseQuantity('-1'), isNull);
    expect(parseQuantity('abc'), isNull);
  });

  test('json: numeric quantity becomes exact text, never a price', () {
    final i = DetectedItem.fromJson({
      'source': 'nss kilo',
      'quantity': 0.5,
      'unit': 'kg',
      'needsReview': true,
    });
    expect(i.quantity, '0.5');
    expect(i.productId, isNull);
    expect(i.toJson().containsKey('amount'), isFalse);
  });

  Future<(FakeExtraction, List<NoteReview?>)> open(
    WidgetTester t, {
    String text = 'zouz kilo tmatem, thletha khobz, tomate',
    Locale locale = const Locale('fr'),
  }) async {
    final fake = FakeExtraction();
    final results = <NoteReview?>[];
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [extractionRepositoryProvider.overrideWithValue(fake)],
        child: MaterialApp(
          locale: locale,
          theme: buildTheme(arabic: locale.languageCode == 'ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async => results.add(
                await Navigator.of(c).push<NoteReview>(
                  MaterialPageRoute(
                    builder: (_) => NoteReviewScreen(
                      customer: cust('a', 'Ahmed', '75'),
                      amount: Money.parse('20'),
                      text: text,
                    ),
                  ),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    return (fake, results);
  }

  testWidgets('UI 37: text, detected items, review flags, amount untouched', (
    t,
  ) async {
    final (fake, results) = await open(t);
    expect(find.text('Vérifier le vocal'), findsOneWidget);
    expect(find.text('Ahmed • Ajouter un crédit 20,000 DT'), findsOneWidget);
    expect(find.text('2 kg'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('À vérifier'), findsOneWidget);
    expect(find.text('Le montant saisi reste inchangé.'), findsOneWidget);

    // Ignore the unquantified tomato, fix the bread unit.
    await t.tap(find.byTooltip('Ignorer').last);
    await t.pump();
    expect(find.text('?'), findsNothing);
    await t.tap(find.text('Pain'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Quantité'), '3,5');
    await t.tap(find.text('Enregistrer').last);
    await t.pumpAndSettle();
    expect(find.text('3,5'), findsOneWidget);

    await t.tap(find.text('Utiliser cette note'));
    await t.pumpAndSettle();
    final r = results.single!;
    expect(r.text, 'zouz kilo tmatem, thletha khobz, tomate');
    expect(r.items[1].quantity, '3.5');
    expect(r.items[1].state, ReviewState.confirmed);
    expect(r.items[2].state, ReviewState.removed);
    expect(fake.texts.length, 1);
  });

  testWidgets('editing the text re-runs extraction; unknown words stay', (
    t,
  ) async {
    final (fake, _) = await open(t);
    await t.tap(find.text('Modifier le texte'));
    await t.pump();
    await t.enterText(
      find.byType(TextField).first,
      'zouz kilo tmatem, zouz kilo karmous',
    );
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(fake.texts.last, 'zouz kilo tmatem, zouz kilo karmous');
    expect(find.text('Produit non reconnu'), findsOneWidget);
    expect(find.text('zouz kilo karmous'), findsOneWidget);
  });

  testWidgets('extraction failure never blocks the note', (t) async {
    final fake = FakeExtraction()..failWith = const ApiError('network');
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    NoteReview? result;
    await t.pumpWidget(
      ProviderScope(
        overrides: [extractionRepositoryProvider.overrideWithValue(fake)],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async => result = await Navigator.of(c).push(
                MaterialPageRoute(
                  builder: (_) => NoteReviewScreen(
                    customer: cust('a', 'Ahmed', '75'),
                    text: 'zouz kilo tmatem',
                  ),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.byType(StatusNotice), findsOneWidget);
    await t.tap(find.text('Utiliser cette note'));
    await t.pumpAndSettle();
    expect(result!.text, 'zouz kilo tmatem');
    expect(result!.items, isEmpty);
  });

  testWidgets('Arabic shows Arabic names and unit labels', (t) async {
    await open(t, locale: const Locale('ar'));
    expect(find.text('طماطم'), findsOneWidget);
    expect(find.text('2 كغ'), findsOneWidget);
  });
}
