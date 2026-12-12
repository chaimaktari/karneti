import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/models.dart';
import '../../../core/l10n/gen/app_localizations.dart';
import '../../../core/network/api_error.dart';
import '../../../core/search/search_normalizer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/components.dart';
import '../../business/business_profile.dart';
import '../data/customers_repository.dart';

/// Where a picked/created customer leads: its sheet, the credit entry (UI 13) or the payment (UI 19).
enum CustomerFlow { detail, credit, payment }

String flowPath(CustomerFlow flow, String id) => switch (flow) {
  CustomerFlow.detail => '/customers/$id',
  CustomerFlow.credit => '/customers/$id/credit',
  CustomerFlow.payment => '/customers/$id/payment',
};

CustomerFlow parseFlow(String? s) =>
    CustomerFlow.values.asNameMap()[s] ?? CustomerFlow.detail;

/// Search box + "Nouveau client" + list. Shared by UI 08 and UI 11.
class CustomerList extends ConsumerStatefulWidget {
  const CustomerList({super.key, required this.flow, this.footer});

  final CustomerFlow flow;
  final String? footer;

  @override
  ConsumerState<CustomerList> createState() => _CustomerListState();
}

class _CustomerListState extends ConsumerState<CustomerList> {
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String q) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 200),
      () => setState(() => _query = q),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final customers = ref.watch(customersProvider);
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l.searchCustomer,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            icon: const Icon(Icons.person_add_alt_1),
            label: Text(l.newCustomer),
            onPressed: () =>
                context.push('/customers/new?then=${widget.flow.name}'),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: customers.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => EmptyState(
              icon: Icons.cloud_off,
              message: ApiError.from(e).message(l),
              action: FilledButton(
                onPressed: () => ref.invalidate(customersProvider),
                child: Text(l.retry),
              ),
            ),
            data: (all) {
              final list = all
                  .where((c) => customerMatches(_query, c.name, c.phone))
                  .toList();
              if (all.isEmpty) {
                return EmptyState(
                  icon: Icons.people_outline,
                  message: l.emptyCustomers,
                );
              }
              if (list.isEmpty) {
                return EmptyState(icon: Icons.search_off, message: l.noResults);
              }
              return RefreshIndicator(
                onRefresh: () => ref.refresh(customersProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: list.length + (widget.footer == null ? 0 : 1),
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    if (i == list.length) {
                      return Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          widget.footer!,
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    final c = list[i];
                    return CustomerRow(
                      name: c.name,
                      balance: c.balance,
                      status: profile.statusFor(c.balance),
                      onTap: () => context.push(flowPath(widget.flow, c.id)),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// UI 08: Clients tab.
class CustomersScreen extends StatelessWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.myCustomers)),
      body: const CustomerList(flow: CustomerFlow.detail),
    );
  }
}

/// UI 11: pick a customer, then straight to UI 13 (credit) or UI 19 (payment).
class PickCustomerScreen extends StatelessWidget {
  const PickCustomerScreen({super.key, required this.flow});

  final CustomerFlow flow;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.pickCustomer)),
      body: CustomerList(flow: flow, footer: l.tapHint),
    );
  }
}

/// UI 09 (create) and discreet edit when [existing] is set.
class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({
    super.key,
    this.then = CustomerFlow.detail,
    this.existing,
  });

  final CustomerFlow then;
  final Customer? existing;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _note = TextEditingController(text: widget.existing?.note);
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final n = ref.read(customersProvider.notifier);
    try {
      final existing = widget.existing;
      if (existing == null) {
        final c = await n.create(
          name: _name.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        );
        if (mounted) context.pushReplacement(flowPath(widget.then, c.id));
      } else {
        // '' clears an optional field on the server.
        await n.edit(
          existing,
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          note: _note.text.trim(),
        );
        if (mounted) context.pop();
      }
    } catch (e) {
      final err = ApiError.from(e);
      if (mounted) {
        final l = AppLocalizations.of(context);
        setState(
          () => _error = err.code == 'VERSION_CONFLICT'
              ? l.errVersionConflict
              : err.message(l),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? l.editCustomer : l.newCustomer)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!editing) ...[
                      Text(
                        l.onlyNameRequired,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(l.nameEnough),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _name,
                      autofocus: !editing,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? l.fieldRequired : null,
                      decoration: InputDecoration(labelText: l.customerName),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      maxLength: 20,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: l.phoneOptional,
                        hintText: l.phoneHint,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _note,
                      maxLength: 500,
                      decoration: InputDecoration(
                        labelText: l.noteOptional,
                        hintText: l.noteHint,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_error != null) ...[
                      StatusNotice(kind: NoticeKind.danger, message: _error!),
                      const SizedBox(height: 16),
                    ],
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            )
                          : Text(editing ? l.save : l.addCustomer),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: Text(l.cancel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final customerProvider = Provider.family<Customer?, String>((ref, id) {
  final list = ref.watch(customersProvider).value ?? const <Customer>[];
  for (final c in list) {
    if (c.id == id) return c;
  }
  return null;
});

/// UI 10: balance and the two main actions.
class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.id, this.history});

  final String id;

  /// Recent operations section, provided by the history module (P07).
  final Widget? history;

  Future<void> _archive(BuildContext context, WidgetRef ref, Customer c) async {
    final l = AppLocalizations.of(context);
    if (c.balance.millimes != 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.archiveOnlyZero)));
      return;
    }
    if (!await showConfirmDialog(
      context,
      title: l.archiveCustomer,
      message: l.archiveConfirm,
      destructive: true,
    )) {
      return;
    }
    try {
      await ref.read(customersProvider.notifier).edit(c, archived: true);
      if (context.mounted) context.go('/customers');
    } catch (e) {
      final err = ApiError.from(e);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err.code == 'CUSTOMER_HAS_BALANCE'
                  ? l.errHasBalance
                  : err.message(l),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(customerProvider(id));
    if (c == null) {
      final loading = ref.watch(customersProvider).isLoading;
      return Scaffold(
        appBar: AppBar(),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(icon: Icons.search_off, message: l.noResults),
      );
    }
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    final status = profile.statusFor(c.balance);
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'edit'
                ? Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CustomerFormScreen(existing: c),
                    ),
                  )
                : _archive(context, ref, c),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(l.editCustomer)),
              PopupMenuItem(value: 'archive', child: Text(l.archiveCustomer)),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: KColors.primaryDeep,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.owesYou, style: const TextStyle(color: KColors.white)),
                  MoneyText(
                    c.balance,
                    style: const TextStyle(
                      color: KColors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (c.confirmedBalance != null)
                    Text(
                      '${l.confirmedBalance(c.confirmedBalance!.format())} • ${l.pendingTag}',
                      style: const TextStyle(color: KColors.white),
                    ),
                ],
              ),
            ),
          ),
          if (status == CustomerStatus.nearLimit ||
              status == CustomerStatus.blocked) ...[
            const SizedBox(height: 12),
            StatusNotice(
              kind: status == CustomerStatus.blocked
                  ? NoticeKind.danger
                  : NoticeKind.warning,
              message: status == CustomerStatus.blocked
                  ? l.statusLimitReached
                  : l.statusNearLimit,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(l.addCredit),
            onPressed: () => context.push(flowPath(CustomerFlow.credit, c.id)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.payments_outlined),
            label: Text(l.hePaid),
            onPressed: c.balance.millimes == 0
                ? null
                : () => context.push(flowPath(CustomerFlow.payment, c.id)),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.description_outlined),
            label: Text(l.seeStatement),
            onPressed: () => context.push('/customers/${c.id}/statement'),
          ),
          const SizedBox(height: 16),
          Text(
            l.lastOperations,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          history ?? Text(l.noOperations),
        ],
      ),
    );
  }
}
