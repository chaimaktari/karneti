import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
import '../../voice/presentation/voice_record_screen.dart';
import '../data/ledger_repository.dart';

/// Header card: selected customer and current balance.
class SelectedCustomerCard extends StatelessWidget {
  const SelectedCustomerCard({super.key, required this.customer, this.label});

  final Customer customer;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: KColors.cream,
              foregroundColor: KColors.primaryDeep,
              child: Text(customer.name.characters.first),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(label ?? l.selectedCustomer),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Very large text: the amount shrinks to fit, never gets cut.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: MoneyText(
                  customer.balance,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Voice button under the note (P10); a test or platform can override it with null.
final voiceNoteButtonProvider =
    Provider<
      Widget Function(Customer, Money?, void Function(String, String?))?
    >((ref) => voiceNoteButton);

/// UI 13 (+ UI 39 near limit, UI 40 blocked). The amount typed is the only financial reference.
class CreditScreen extends ConsumerStatefulWidget {
  const CreditScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends ConsumerState<CreditScreen> {
  final _note = TextEditingController();
  Money? _amount;
  String? _voiceId;
  bool _busy = false;
  String? _error;

  /// One id per intended credit: a retry after a network error reuses it, so the server
  /// never records the credit twice. Changing the amount or note starts a new intent.
  String _operationId = const Uuid().v4();

  void _newIntent() => _operationId = const Uuid().v4();

  Future<void> _save(Customer c) async {
    final amount = _amount;
    if (_busy || amount == null || amount.millimes == 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final l = AppLocalizations.of(context);
    try {
      final note = _note.text.trim();
      final r = await ref
          .read(ledgerRepositoryProvider)
          .credit(
            c.id,
            _operationId,
            amount,
            note: note.isEmpty ? null : note,
            voiceId: _voiceId,
          );
      ref.read(customersProvider.notifier).upsert(withBalance(c, r.balance));
      ref.invalidate(historyProvider(c.id));
      if (mounted) {
        context.pushReplacement('/customers/${c.id}/credit/done', extra: r);
      }
    } catch (e) {
      final err = ApiError.from(e);
      String msg = err.message(l);
      if (err.code == 'CREDIT_LIMIT_EXCEEDED') {
        final max = Money.fromJson(err.data['maxAllowed'] as String);
        final limit = Money.fromJson(err.data['limit'] as String);
        msg =
            '${l.creditBlocked(limit.format())} ${l.youCanAddAtMost(max.format())}';
        // The server's balance is the truth: refresh it.
        ref
            .read(customersProvider.notifier)
            .upsert(
              withBalance(c, Money.fromJson(err.data['balance'] as String)),
            );
        _newIntent();
      }
      if (mounted) setState(() => _error = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    final amount = _amount ?? Money.zero;
    final check = LimitCheck.of(profile, c.balance, amount);
    final after = c.balance.millimes + amount.millimes;
    final voice = ref.watch(voiceNoteButtonProvider);
    final blocked = check.result == CreditCheck.blocked;
    return Scaffold(
      appBar: AppBar(title: Text(l.addCredit)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SelectedCustomerCard(customer: c),
                if (check.maxAllowed != null &&
                    check.result != CreditCheck.ok &&
                    !blocked) ...[
                  const SizedBox(height: 8),
                  Text(
                    l.canStillTake(check.maxAllowed!.format()),
                    style: const TextStyle(
                      color: KColors.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                MoneyInput(
                  label: l.creditAmount,
                  autofocus: true,
                  onChanged: (v) => setState(() {
                    _amount = v;
                    _error = null;
                    _newIntent();
                  }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _note,
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 3,
                  onChanged: (_) => _newIntent(),
                  decoration: InputDecoration(
                    labelText: l.purchaseNote,
                    hintText: l.purchaseNoteHint,
                  ),
                ),
                if (voice != null)
                  voice(
                    c,
                    _amount,
                    (text, voiceId) => setState(() {
                      if (text.isNotEmpty) _note.text = text;
                      _voiceId = voiceId;
                      _newIntent();
                    }),
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(blocked ? l.balanceAfter : l.newBalance),
                        ),
                        if (after <= Money.maxMillimes)
                          MoneyText(
                            Money.ofMillimes(after),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: blocked
                                  ? KColors.danger
                                  : KColors.primaryDeep,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (check.result == CreditCheck.reachesLimit &&
                    amount.millimes > 0) ...[
                  StatusNotice(
                    kind: NoticeKind.warning,
                    message:
                        '${l.afterCreditReached(Money.ofMillimes(after).format())}\n${l.needPaymentFirst}',
                  ),
                  const SizedBox(height: 12),
                ] else if (check.result == CreditCheck.near &&
                    amount.millimes > 0) ...[
                  StatusNotice(
                    kind: NoticeKind.warning,
                    message: l.limitNearAlert(profile.limitAmount.format()),
                  ),
                  const SizedBox(height: 12),
                ],
                if (blocked) ...[
                  StatusNotice(
                    kind: NoticeKind.danger,
                    message:
                        '${l.creditBlocked(profile.limitAmount.format())} ${l.youCanAddAtMost(check.maxAllowed!.format())}',
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...[
                  StatusNotice(kind: NoticeKind.danger, message: _error!),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _busy || blocked || amount.millimes == 0
                      ? null
                      : () => _save(c),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Text(l.saveCredit),
                ),
                if (blocked && c.balance.millimes > 0) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () =>
                        context.pushReplacement('/customers/${c.id}/payment'),
                    child: Text(l.hePaid),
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

Customer withBalance(Customer c, Money balance) => Customer(
  id: c.id,
  name: c.name,
  phone: c.phone,
  note: c.note,
  balance: balance,
  version: c.version,
  archived: c.archived,
);

/// UI 18 (credit) and UI 20 (payment) confirmation.
class OperationDoneScreen extends ConsumerWidget {
  const OperationDoneScreen({
    super.key,
    required this.customerId,
    required this.result,
  });

  final String customerId;
  final LedgerResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(customerProvider(customerId));
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    final credit = result.entry.type == EntryType.credit;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: KColors.primary,
                    size: 72,
                  ),
                  if (result.entry.status == SyncStatus.pending) ...[
                    const SizedBox(height: 8),
                    StatusNotice(
                      kind: NoticeKind.warning,
                      message: l.savedOnDevice,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(l.amountReference, textAlign: TextAlign.center),
                  Text(
                    credit ? l.creditAdded : l.paymentSaved,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Center(
                    child: MoneyText(
                      result.entry.amount,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: KColors.primaryDeep,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.nowOwes(c?.name ?? '', result.balance.format()),
                    textAlign: TextAlign.center,
                  ),
                  if (credit && result.alert) ...[
                    const SizedBox(height: 12),
                    StatusNotice(
                      kind: NoticeKind.warning,
                      message: l.limitNearAlert(profile.limitAmount.format()),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => context.go('/home'),
                    child: Text(l.done),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => context.go(
                      '/customers/$customerId/entries/${result.entry.id}',
                    ),
                    child: Text(credit ? l.seeDetail : l.shareReceipt),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// UI 38: one global limit, off by default, alert from 90 %.
class LimitScreen extends ConsumerStatefulWidget {
  const LimitScreen({super.key});

  @override
  ConsumerState<LimitScreen> createState() => _LimitScreenState();
}

class _LimitScreenState extends ConsumerState<LimitScreen> {
  bool? _enabled;
  Money? _amount;
  bool _busy = false;
  String? _error;

  Future<void> _save(BusinessProfile p) async {
    final l = AppLocalizations.of(context);
    final enabled = _enabled ?? p.limitEnabled;
    final amount = _amount ?? p.limitAmount;
    if (enabled && amount.millimes == 0) {
      setState(() => _error = l.amountInvalid);
      return;
    }
    final lowering = enabled && (!p.limitEnabled || amount < p.limitAmount);
    if (lowering) {
      final over = (await ref.read(customersProvider.future))
          .where((c) => c.balance > amount)
          .length;
      if (!mounted) return;
      if (over > 0 &&
          !await showConfirmDialog(
            context,
            title: l.limitTitle,
            message: l.lowerLimitWarning('$over'),
          )) {
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(businessProfileProvider.notifier)
          .save(limitEnabled: enabled, limitAmount: amount);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.limitSaved)));
        context.pop();
      }
    } catch (e) {
      final err = ApiError.from(e);
      if (mounted) {
        setState(
          () => _error = err.code == 'VERSION_CONFLICT'
              ? l.errVersionConflict
              : err.message(l),
        );
      }
      if (err.code == 'VERSION_CONFLICT') {
        ref.invalidate(businessProfileProvider);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = ref.watch(businessProfileProvider).value;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final enabled = _enabled ?? p.limitEnabled;
    // Proposal from the design book when the limit was never configured.
    final shown =
        _amount ??
        (p.limitAmount.millimes == 0 ? Money.parse('100') : p.limitAmount);
    final alertAt = Money.ofMillimes(shown.millimes * 9 ~/ 10);
    return Scaffold(
      appBar: AppBar(title: Text(l.limitTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l.limitSubtitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(l.sameLimitAll),
                const SizedBox(height: 16),
                Card(
                  child: SwitchListTile(
                    value: enabled,
                    onChanged: (v) => setState(() => _enabled = v),
                    title: Text(l.limitEnabled),
                    subtitle: Text(l.appliedToShop),
                  ),
                ),
                const SizedBox(height: 16),
                MoneyInput(
                  label: l.maxPerCustomer,
                  initial: shown,
                  onChanged: (v) => setState(() => _amount = v ?? Money.zero),
                ),
                const SizedBox(height: 12),
                StatusNotice(
                  kind: NoticeKind.info,
                  message:
                      '${l.alertFrom90(alertAt.format())}\n${l.beyondLimitNoCredit}',
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  StatusNotice(kind: NoticeKind.danger, message: _error!),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => _save(p),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Text(l.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
