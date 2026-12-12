import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../core/l10n/gen/app_localizations.dart';
import '../../core/money/money.dart';
import '../../core/network/api_error.dart';
import '../../core/ui/components.dart';
import '../credits/presentation/payment_screens.dart' show formatDay;
import 'statement_pdf.dart';
import 'statement_repository.dart';

/// Hands a PDF to the user. Nothing is ever sent automatically: the person picks the app or place.
abstract class PdfShare {
  /// Native share sheet (WhatsApp when installed) on mobile and macOS; opens the file on
  /// Windows/Linux; downloads on the Web. Returns false when cancelled.
  Future<bool> share(Uint8List pdf, String filename);

  /// Save dialog on desktop; share sheet ("Save to Files") on mobile; download on the Web.
  Future<bool> save(Uint8List pdf, String filename);
}

class NativePdfShare implements PdfShare {
  bool get _desktop =>
      !kIsWeb &&
      const {
        TargetPlatform.windows,
        TargetPlatform.macOS,
        TargetPlatform.linux,
      }.contains(defaultTargetPlatform);

  @override
  Future<bool> share(Uint8List pdf, String filename) =>
      Printing.sharePdf(bytes: pdf, filename: filename);

  @override
  Future<bool> save(Uint8List pdf, String filename) async {
    if (!_desktop) return share(pdf, filename);
    final target = await getSaveLocation(
      suggestedName: filename,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf']),
      ],
    );
    if (target == null) return false;
    await XFile.fromData(
      pdf,
      mimeType: 'application/pdf',
      name: filename,
    ).saveTo(target.path);
    return true;
  }
}

final pdfShareProvider = Provider<PdfShare>((ref) => NativePdfShare());
final pdfFontsProvider = FutureProvider<PdfFonts>((ref) => PdfFonts.load());

String pdfFilename(String prefix, String name, DateTime at) {
  final safe = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final d = at.toLocal();
  final date =
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return '${prefix}_${safe}_$date.pdf';
}

/// UI 23: statement preview, then share or save the PDF.
class StatementScreen extends ConsumerStatefulWidget {
  const StatementScreen({super.key, required this.customerId});
  final String customerId;

  @override
  ConsumerState<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends ConsumerState<StatementScreen> {
  StatementPeriod _period = StatementPeriod.all;
  bool _busy = false;

  Future<void> _export(Statement s, {required bool share}) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final fonts = await ref.read(pdfFontsProvider.future);
      final bytes = Uint8List.fromList(await buildStatementPdf(s, l, fonts));
      final name = pdfFilename(l.statementFile, s.customerName, s.generatedAt);
      final sharer = ref.read(pdfShareProvider);
      final done = share
          ? await sharer.share(bytes, name)
          : await sharer.save(bytes, name);
      if (done && !share && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.pdfSaved)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiError.from(e).message(l))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final query = (customerId: widget.customerId, period: _period);
    final async = ref.watch(statementProvider(query));
    Widget total(String label, Money m, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Wrap: with large text the amount moves under its label instead of overflowing.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(label),
          MoneyText(
            m,
            style: strong ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.statementTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<StatementPeriod>(
            segments: [
              ButtonSegment(
                value: StatementPeriod.all,
                label: Text(l.periodAll),
              ),
              ButtonSegment(
                value: StatementPeriod.thisMonth,
                label: Text(l.periodMonth),
              ),
              ButtonSegment(
                value: StatementPeriod.last30Days,
                label: Text(l.period30),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
          const SizedBox(height: 16),
          ...async.when(
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (e, _) => [
              StatusNotice(
                kind: NoticeKind.danger,
                message: ApiError.from(e).message(l),
              ),
              TextButton(
                onPressed: () => ref.invalidate(statementProvider(query)),
                child: Text(l.retry),
              ),
            ],
            data: (s) => [
              if (s.provisional) ...[
                StatusNotice(kind: NoticeKind.warning, message: l.notSynced),
                const SizedBox(height: 12),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.customerName,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(l.statementDate(formatDay(context, s.generatedAt))),
                      const Divider(height: 24),
                      if (s.from != null)
                        total(l.openingBalance, s.openingBalance),
                      total(l.totalPurchases, s.credits),
                      total(l.moneyReceived, s.payments),
                      if (s.corrections.millimes > 0)
                        total(l.correctionsTotal, s.corrections),
                      const Divider(height: 24),
                      total(l.balanceDue, s.closingBalance, strong: true),
                    ],
                  ),
                ),
              ),
              if (s.truncated) ...[
                const SizedBox(height: 8),
                Text(l.statementTruncated),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.share),
                label: Text(l.shareWhatsApp),
                onPressed: _busy ? null : () => _export(s, share: true),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(l.savePdf),
                onPressed: _busy ? null : () => _export(s, share: false),
              ),
              const SizedBox(height: 8),
              Text(
                l.shareHint,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Partager le reçu" on UI 22.
class ShareReceiptButton extends ConsumerStatefulWidget {
  const ShareReceiptButton({super.key, required this.entryId});
  final String entryId;

  @override
  ConsumerState<ShareReceiptButton> createState() => _ShareReceiptButtonState();
}

class _ShareReceiptButtonState extends ConsumerState<ShareReceiptButton> {
  bool _busy = false;

  Future<void> _share() async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final r = await ref
          .read(statementRepositoryProvider)
          .receipt(widget.entryId);
      final fonts = await ref.read(pdfFontsProvider.future);
      final bytes = Uint8List.fromList(await buildReceiptPdf(r, l, fonts));
      await ref
          .read(pdfShareProvider)
          .share(
            bytes,
            pdfFilename(l.receiptFile, r.customerName, r.generatedAt),
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiError.from(e).message(l))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.receipt_long_outlined),
    label: Text(AppLocalizations.of(context).shareReceipt),
    onPressed: _busy ? null : _share,
  );
}
