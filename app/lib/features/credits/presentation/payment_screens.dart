import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/models.dart';
import '../../../core/l10n/gen/app_localizations.dart';
import '../../../core/money/money.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/components.dart';
import '../../business/business_profile.dart';
import '../../customers/data/customers_repository.dart';
import '../../customers/presentation/customer_screens.dart';
import '../../statements/statement_screen.dart';
import '../../voice/presentation/voice_record_screen.dart';
import '../data/ledger_repository.dart';
import 'credit_screens.dart';

String formatDay(BuildContext context, DateTime d) =>
    DateFormat.yMMMMd(Localizations.localeOf(context).toLanguageTag())
        .format(d.toLocal());

/// UI 19: free amount or "settle all"; payments stay possible even when the customer is blocked.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  Money? _amount;
  Money? _prefill;
  int _fill = 0;
  bool _busy = false;
  String? _error;

  /// Same retry rule as credits: one id per intended payment.
  String _operationId = const Uuid().v4();

  Future<void> _save(Customer c) async {
    final amount = _amount;
    if (_busy || amount == null || amount.millimes == 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final l = AppLocalizations.of(context);
    try {
      final r = await ref
          .read(ledgerRepositoryProvider)
          .payment(c.id, _operationId, amount);
      ref.read(customersProvider.notifier).upsert(withBalance(c, r.balance));
      ref.invalidate(historyProvider(c.id));
      if (mounted) {
        context.pushReplacement('/customers/${c.id}/payment/done', extra: r);
      }
    } catch (e) {
      final err = ApiError.from(e);
      if (err.code == 'PAYMENT_EXCEEDS_BALANCE') {
        ref
            .read(customersProvider.notifier)
            .upsert(
              withBalance(c, Money.fromJson(err.data['balance'] as String)),
            );
        _operationId = const Uuid().v4();
      }
      if (mounted) setState(() => _error = err.message(l));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changed(Money? v) => setState(() {
    _amount = v;
    _error = null;
    _operationId = const Uuid().v4();
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(customerProvider(widget.customerId));
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final amount = _amount ?? Money.zero;
    final left = c.balance.millimes - amount.millimes;
    final tooHigh = left < 0;
    return Scaffold(
      appBar: AppBar(title: Text(l.hePaid)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SelectedCustomerCard(customer: c, label: l.owesYou),
                const SizedBox(height: 16),
                if (c.balance.millimes == 0)
                  StatusNotice(kind: NoticeKind.info, message: l.nothingToPay)
                else ...[
                  MoneyInput(
                    key: ValueKey(_fill),
                    label: l.howMuchPaid,
                    initial: _prefill,
                    autofocus: true,
                    onChanged: _changed,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      _prefill = c.balance;
                      _fill++;
                      _changed(c.balance);
                    }),
                    child: Text(l.payAll(c.balance.format())),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: tooHigh ? null : const Color(0xFFE3F1E9),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.remainingToPay),
                          if (!tooHigh)
                            MoneyText(
                              Money.ofMillimes(left),
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                color: KColors.primaryDeep,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (tooHigh) ...[
                    StatusNotice(
                      kind: NoticeKind.danger,
                      message: l.paymentTooHigh(c.balance.format()),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_error != null) ...[
                    StatusNotice(kind: NoticeKind.danger, message: _error!),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    icon: const Icon(Icons.check),
                    onPressed: _busy || tooHigh || amount.millimes == 0
                        ? null
                        : () => _save(c),
                    label: _busy
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Text(l.confirmPayment),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One history line: kind (icon + label, never color alone), date, signed amount.
class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry, this.onTap});

  final LedgerEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final e = entry;
    final (icon, title) = switch (e.type) {
      EntryType.credit => (Icons.receipt_long_outlined, l.entryCredit),
      EntryType.payment => (Icons.payments_outlined, l.entryPayment),
      EntryType.reversal => (Icons.undo, l.entryReversal),
    };
    final reversed = e.reversedBy != null;
    final subtitle = [
      formatDay(context, e.occurredAt),
      if (e.status == SyncStatus.pending) l.pendingTag,
      if (e.status == SyncStatus.rejected) l.rejectedTag,
      if (reversed) l.reversedTag,
      if (e.note != null) e.note!,
      if (e.reason != null) e.reason!,
    ].join(' • ');
    return Card(
      child: ListTile(
        minTileHeight: KSizes.tap + 16,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: KColors.cream,
          foregroundColor: KColors.primaryDeep,
          child: Icon(icon),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: MoneyText(
          e.amount,
          sign: e.type == EntryType.credit ? '+' : '−',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: e.type == EntryType.credit
                ? KColors.primaryDeep
                : KColors.ink,
            decoration: reversed ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

/// Recent operations on UI 10, with a link to the full history.
class RecentEntries extends ConsumerWidget {
  const RecentEntries({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final page = ref.watch(historyProvider(customerId));
    return page.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text(ApiError.from(e).message(l)),
      data: (p) => p.items.isEmpty
          ? Text(l.noOperations)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final e in p.items.take(5))
                  EntryTile(
                    entry: e,
                    onTap: () =>
                        context.push('/customers/$customerId/entries/${e.id}'),
                  ),
                if (p.items.length > 5 || p.nextCursor != null)
                  TextButton(
                    onPressed: () =>
                        context.push('/customers/$customerId/history'),
                    child: Text(l.seeAll),
                  ),
              ],
            ),
    );
  }
}

/// UI 21: full history with the remaining balance and limit state.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(customerProvider(customerId));
    final page = ref.watch(historyProvider(customerId));
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    final status = c == null ? null : profile.statusFor(c.balance);
    final warn =
        status == CustomerStatus.nearLimit || status == CustomerStatus.blocked;
    return Scaffold(
      appBar: AppBar(title: Text(l.historyOf(c?.name ?? ''))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (c != null)
            Card(
              color: warn ? const Color(0xFFFBEBCB) : null,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.statusOwes),
                    MoneyText(
                      c.balance,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: warn ? KColors.warning : KColors.primaryDeep,
                      ),
                    ),
                    if (warn)
                      Text(
                        status == CustomerStatus.blocked
                            ? l.statusLimitReached
                            : l.statusNearLimit,
                        style: const TextStyle(color: KColors.warning),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            l.allOperations,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ...page.when(
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (e, _) => [Text(ApiError.from(e).message(l))],
            data: (p) => [
              if (p.items.isEmpty) Text(l.noOperations),
              for (final e in p.items)
                EntryTile(
                  entry: e,
                  onTap: () =>
                      context.push('/customers/$customerId/entries/${e.id}'),
                ),
              if (p.nextCursor != null)
                TextButton(
                  onPressed: () =>
                      ref.read(historyProvider(customerId).notifier).loadMore(),
                  child: Text(l.loadMore),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// UI 22: amount, note and dates; credits can be corrected once.
class EntryDetailScreen extends ConsumerWidget {
  const EntryDetailScreen({
    super.key,
    required this.customerId,
    required this.entryId,
  });

  final String customerId;
  final String entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(customerProvider(customerId));
    final entry = ref.watch(entryProvider(entryId));
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (entry.value?.type) {
          EntryType.payment => l.paymentDetail,
          EntryType.reversal => l.correctionDetail,
          _ => l.creditDetail,
        }),
      ),
      body: entry.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline,
          message: ApiError.from(e).message(l),
        ),
        data: (e) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${c?.name ?? ''} • ${formatDay(context, e.occurredAt)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFE3F1E9),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(switch (e.type) {
                      EntryType.credit => l.creditRecorded,
                      EntryType.payment => l.paymentSaved,
                      EntryType.reversal => l.entryReversal,
                    }),
                    MoneyText(
                      e.amount,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: KColors.primaryDeep,
                        decoration: e.reversedBy != null
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (e.reversedBy != null) Text(l.reversedTag),
                  ],
                ),
              ),
            ),
            if (e.note != null) ...[
              const SizedBox(height: 16),
              Text(
                l.purchaseNoteTitle,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(e.note!),
                ),
              ),
            ],
            if (e.voiceId != null) ...[
              const SizedBox(height: 8),
              VoicePlayButton(voiceId: e.voiceId!),
            ],
            if (e.reason != null) ...[
              const SizedBox(height: 12),
              Text(l.correctionReason(e.reason!)),
            ],
            if (e.recordedAt != null) ...[
              const SizedBox(height: 12),
              Text(
                l.recordedOn(formatDay(context, e.recordedAt!)),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 24),
            ShareReceiptButton(entryId: e.id),
            if (e.type == EntryType.credit && e.reversedBy == null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => context.push(
                  '/customers/$customerId/entries/$entryId/correct',
                ),
                child: Text(l.reportError),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// UI 24: mandatory reason; the credit stays in history and is cancelled by an inverse entry.
class CorrectionScreen extends ConsumerStatefulWidget {
  const CorrectionScreen({
    super.key,
    required this.customerId,
    required this.entryId,
  });

  final String customerId;
  final String entryId;

  @override
  ConsumerState<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends ConsumerState<CorrectionScreen> {
  final _reason = TextEditingController();
  final _operationId = const Uuid().v4();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save(LedgerEntry credit) async {
    final l = AppLocalizations.of(context);
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = l.reasonRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(ledgerRepositoryProvider)
          .reverse(credit, _operationId, reason);
      final c = ref.read(customerProvider(widget.customerId));
      if (c != null) {
        ref.read(customersProvider.notifier).upsert(withBalance(c, r.balance));
      }
      ref.invalidate(historyProvider(widget.customerId));
      ref.invalidate(entryProvider(widget.entryId));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.correctionSaved)));
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message(l));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final entry = ref.watch(entryProvider(widget.entryId));
    return Scaffold(
      appBar: AppBar(title: Text(l.correctError)),
      body: entry.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline,
          message: ApiError.from(e).message(l),
        ),
        data: (e) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFFF7E1E1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.creditConcerned,
                      style: const TextStyle(color: KColors.danger),
                    ),
                    MoneyText(
                      e.amount,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: KColors.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: l.why,
                hintText: l.whyHint,
              ),
            ),
            const SizedBox(height: 8),
            StatusNotice(kind: NoticeKind.warning, message: l.reversalExplain),
            if (_error != null) ...[
              const SizedBox(height: 12),
              StatusNotice(kind: NoticeKind.danger, message: _error!),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: KColors.danger),
              onPressed: _busy || e.reversedBy != null ? null : () => _save(e),
              child: Text(l.confirmCorrection),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.pop(),
              child: Text(l.cancel),
            ),
          ],
        ),
      ),
    );
  }
}
