import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/domain/models.dart';
import '../../core/l10n/gen/app_localizations.dart';
import '../../core/money/money.dart';
import 'statement_repository.dart';

/// Embedded fonts (OFL, assets/fonts/OFL.txt): Lato for Latin and digits, Noto Sans Arabic for Arabic.
class PdfFonts {
  const PdfFonts(this.latin, this.latinBold, this.arabic, this.raw);

  final pw.Font latin;
  final pw.Font latinBold;
  final pw.Font arabic;

  /// Font files, to check that every character can be drawn.
  final List<ByteData> raw;

  static Future<PdfFonts> load() async {
    final files = [
      for (final f in const [
        'Lato-Regular.ttf',
        'Lato-Bold.ttf',
        'NotoSansArabic.ttf',
      ])
        await rootBundle.load('assets/fonts/$f'),
    ];
    return PdfFonts(
      pw.Font.ttf(files[0]),
      pw.Font.ttf(files[1]),
      pw.Font.ttf(files[2]),
      files,
    );
  }

  /// Characters none of the embedded fonts can draw (would print as empty boxes).
  Set<String> missingGlyphs(String text) {
    final maps = [
      for (final f in [raw[0], raw[2]]) TtfParser(f).charToGlyphIndexMap,
    ];
    return {
      for (final r in text.runes)
        if (r > 0x20 &&
            !const {0x200E, 0x200F}.contains(r) &&
            maps.every((m) => !m.containsKey(r)))
          String.fromCharCode(r),
    };
  }
}

String _amount(Money m, AppLocalizations l) => '${m.format()} ${l.currency}';

String _type(StatementLine e, AppLocalizations l) => switch (e.type) {
  EntryType.credit => l.entryCredit,
  EntryType.payment => l.entryPayment,
  EntryType.reversal => l.entryReversal,
};

pw.ThemeData _theme(PdfFonts f, bool arabic) => arabic
    ? pw.ThemeData.withFont(
        base: f.arabic,
        bold: f.arabic,
        fontFallback: [f.latin],
      )
    : pw.ThemeData.withFont(
        base: f.latin,
        bold: f.latinBold,
        fontFallback: [f.arabic],
      );

pw.Widget _row(String label, String value, {bool bold = false}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 3),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(label),
      pw.Text(
        value,
        style: bold ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null,
      ),
    ],
  ),
);

/// Statement of one customer only; figures exactly as the server gave them (3 decimals).
Future<List<int>> buildStatementPdf(
  Statement s,
  AppLocalizations l,
  PdfFonts fonts,
) async {
  final arabic = l.localeName.startsWith('ar');
  final day = DateFormat.yMMMd(l.localeName);
  final doc = pw.Document(
    title: l.statementOf(s.customerName),
    author: s.merchantName,
    theme: _theme(fonts, arabic),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(32),
      footer: (c) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(l.generatedBy, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(
            '${c.pageNumber}/${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ],
      ),
      build: (c) => [
        pw.Text(
          l.statementOf(s.customerName),
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(s.merchantName),
        pw.Text(l.statementDate(day.format(s.generatedAt.toLocal()))),
        if (s.from != null)
          pw.Text(
            '${day.format(s.from!.toLocal())} – ${day.format((s.to ?? s.generatedAt).toLocal())}',
          ),
        if (s.provisional)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6),
            child: pw.Text(
              l.notSynced,
              style: const pw.TextStyle(color: PdfColors.orange800),
            ),
          ),
        pw.SizedBox(height: 16),
        if (s.from != null)
          _row(l.openingBalance, _amount(s.openingBalance, l)),
        _row(l.totalPurchases, _amount(s.credits, l)),
        _row(l.moneyReceived, _amount(s.payments, l)),
        if (s.corrections.millimes > 0)
          _row(l.correctionsTotal, _amount(s.corrections, l)),
        pw.Divider(),
        _row(l.balanceDue, _amount(s.closingBalance, l), bold: true),
        pw.SizedBox(height: 16),
        if (s.truncated) pw.Text(l.statementTruncated),
        pw.TableHelper.fromTextArray(
          headers: [l.dateLabel, l.operation, l.amountLabel, l.balanceLabel],
          data: [
            for (final e in s.lines)
              [
                day.format(e.occurredAt.toLocal()),
                [
                  _type(e, l),
                  if (e.note != null) e.note!,
                  if (e.reason != null) e.reason!,
                ].join('\n'),
                '${e.type == EntryType.credit ? '+' : '−'}${e.amount.format()}',
                e.balance.format(),
              ],
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellAlignments: {
            2: pw.Alignment.centerRight,
            3: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 8),
        pw.Text(l.amountsInDt, style: const pw.TextStyle(fontSize: 9)),
      ],
    ),
  );
  return doc.save();
}

Future<List<int>> buildReceiptPdf(
  Receipt r,
  AppLocalizations l,
  PdfFonts fonts,
) async {
  final arabic = l.localeName.startsWith('ar');
  final day = DateFormat.yMMMd(l.localeName);
  final e = r.entry;
  final doc = pw.Document(
    title: l.receiptTitle,
    author: r.merchantName,
    theme: _theme(fonts, arabic),
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a6,
      textDirection: arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(20),
      build: (c) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            l.receiptTitle,
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(r.merchantName),
          pw.Text(r.customerName),
          pw.SizedBox(height: 10),
          _row(_type(e, l), _amount(e.amount, l), bold: true),
          _row(l.dateLabel, day.format(e.occurredAt.toLocal())),
          if (e.note != null) pw.Text(e.note!),
          if (e.reason != null) pw.Text(e.reason!),
          if (e.reversedBy != null) pw.Text(l.reversedTag),
          pw.Divider(),
          _row(l.balanceDue, _amount(r.customerBalance, l), bold: true),
          pw.Spacer(),
          pw.Text(l.generatedBy, style: const pw.TextStyle(fontSize: 7)),
        ],
      ),
    ),
  );
  return doc.save();
}
