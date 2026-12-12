import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/l10n/gen/app_localizations.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/features/statements/statement_pdf.dart';
import 'package:karneti/features/statements/statement_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [cust('a', 'Ahmed', '95'), cust('b', 'Sami', '9')];

  testWidgets('UI 23: Ahmed 115 bought, 20 received, 95 due; share as PDF', (
    t,
  ) async {
    final h = Harness(customers: seed);
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a');
    await t.tap(find.text('Voir le relevé'));
    await t.pumpAndSettle();
    expect(h.statements.calls, ['a:null:null'], reason: 'only this customer');
    expect(find.text('Total des achats'), findsOneWidget);
    expect(find.text('115,000 DT'), findsOneWidget);
    expect(find.text('20,000 DT'), findsOneWidget);
    expect(find.text('95,000 DT'), findsOneWidget);
    expect(find.text('Corrections'), findsNothing);
    expect(
      find.text('Non synchronisé : chiffres de la dernière consultation.'),
      findsNothing,
    );

    await t.tap(find.text('Partager sur WhatsApp'));
    await t.pumpAndSettle();
    expect(h.pdf.shared.single, 'releve_Ahmed_2026-12-12.pdf');
    expect(String.fromCharCodes(h.pdf.bytes.single.take(5)), '%PDF-');
    expect(find.text('PDF enregistré.'), findsNothing);
  });

  testWidgets('save, and a cancelled share leaves nothing behind', (t) async {
    final h = Harness(customers: seed);
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/statement');
    await t.tap(find.text('Enregistrer PDF'));
    await t.pumpAndSettle();
    expect(h.pdf.saved.single, endsWith('.pdf'));
    expect(find.text('PDF enregistré.'), findsOneWidget);

    t
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .removeCurrentSnackBar();
    await t.pump();
    h.pdf.accept = false;
    await t.tap(find.text('Partager sur WhatsApp'));
    await t.pumpAndSettle();
    expect(h.pdf.shared, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('corrections and periods', (t) async {
    final h = Harness(customers: seed);
    h.statements.next = ahmedStatement(corrections: true);
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/statement');
    expect(find.text('Corrections'), findsOneWidget);
    expect(find.text('40,000 DT'), findsOneWidget);
    expect(find.text('55,000 DT'), findsOneWidget);
    await t.tap(find.text('Ce mois'));
    await t.pumpAndSettle();
    expect(h.statements.calls.last, startsWith('a:2026-12-01T00:00:00.000'));
    await t.tap(find.text('30 jours'));
    await t.pumpAndSettle();
    expect(h.statements.calls.last, startsWith('a:2026-11-12T09:00:00.000Z'));
  });

  testWidgets('offline: last copy shown as not synchronised', (t) async {
    final h = Harness(customers: seed);
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/statement');
    h.statements.failWith = const ApiError(ApiError.network);
    h.container.invalidate(
      statementProvider((customerId: 'a', period: StatementPeriod.all)),
    );
    await t.pumpAndSettle();
    expect(
      find.text('Non synchronisé : chiffres de la dernière consultation.'),
      findsOneWidget,
    );
    expect(find.text('95,000 DT'), findsOneWidget);
  });

  testWidgets('UI 22 shares a receipt', (t) async {
    final h = Harness(customers: seed);
    h.ledger.entries.add(
      LedgerEntry(
        id: 'e3',
        customerId: 'a',
        type: EntryType.payment,
        amount: Money.parse('20'),
        occurredAt: DateTime.utc(2026, 12, 8),
      ),
    );
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/entries/e3');
    await t.tap(find.text('Partager le reçu'));
    await t.pumpAndSettle();
    expect(h.statements.calls, ['receipt:e3']);
    expect(h.pdf.shared.single, 'recu_Ahmed_2026-12-12.pdf');
  });

  group('PDF', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    for (final lang in ['fr', 'ar']) {
      test(
        '$lang statement and receipt render with no missing glyph',
        () async {
          final l = lookupAppLocalizations(Locale(lang));
          final fonts = await PdfFonts.load();
          final s = ahmedStatement(corrections: true);
          final arabicNote = Statement(
            customerId: s.customerId,
            customerName: 'أحمد Ahmed',
            merchantName: 'حانوت نسيم',
            openingBalance: s.openingBalance,
            credits: s.credits,
            payments: s.payments,
            corrections: s.corrections,
            closingBalance: s.closingBalance,
            generatedAt: s.generatedAt,
            from: DateTime.utc(2026, 12),
            to: DateTime.utc(2026, 12, 12),
            lines: [
              ...s.lines,
              StatementLine(
                id: 'e4',
                type: EntryType.reversal,
                amount: Money.parse('40'),
                balance: Money.parse('55'),
                occurredAt: DateTime.utc(2026, 12, 9),
                note: 'زوز كيلو طماطم و خبزة',
                reason: 'غلطة في المبلغ',
              ),
            ],
          );
          final pdf = await buildStatementPdf(arabicNote, l, fonts);
          expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
          final receipt = await buildReceiptPdf(
            Receipt(
              merchantName: 'حانوت نسيم',
              customerName: 'أحمد',
              entry: arabicNote.lines.last,
              customerBalance: Money.parse('55'),
              generatedAt: s.generatedAt,
            ),
            l,
            fonts,
          );
          expect(String.fromCharCodes(receipt.take(5)), '%PDF-');
          final texts = [
            l.statementOf(arabicNote.customerName),
            l.totalPurchases,
            l.moneyReceived,
            l.correctionsTotal,
            l.balanceDue,
            l.openingBalance,
            l.entryCredit,
            l.entryPayment,
            l.entryReversal,
            l.dateLabel,
            l.operation,
            l.balanceLabel,
            l.amountLabel,
            l.amountsInDt,
            l.generatedBy,
            l.notSynced,
            l.receiptTitle,
            l.statementTruncated,
            l.statementDate('12 déc. 2026'),
            arabicNote.merchantName,
            ...arabicNote.lines.expand((e) => [e.note ?? '', e.reason ?? '']),
            '115,000 95,000 −20,000 +75,000 1/2 – ',
          ];
          expect(fonts.missingGlyphs(texts.join(' ')), isEmpty);
        },
      );
    }

    test('glyph check does catch unsupported characters', () async {
      final fonts = await PdfFonts.load();
      expect(fonts.missingGlyphs('ok 😀'), {'😀'});
    });
  });
}
