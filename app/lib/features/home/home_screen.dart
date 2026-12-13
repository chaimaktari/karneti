import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/domain/models.dart';
import '../../core/l10n/gen/app_localizations.dart';
import '../../core/money/money.dart';
import '../../core/network/api_error.dart';
import '../../core/sync/offline.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/components.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../business/business_profile.dart';
import '../customers/data/customers_repository.dart';
import '../customers/presentation/customer_screens.dart';

class Dashboard {
  const Dashboard({
    required this.totalOwed,
    required this.debtors,
    required this.recent,
  });

  final Money totalOwed;
  final int debtors;
  final List<Customer> recent;

  factory Dashboard.fromJson(Map<String, dynamic> j) => Dashboard(
    totalOwed: Money.fromJson(j['totalOwed'] as String),
    debtors: (j['debtors'] as num).toInt(),
    recent: [
      for (final c in j['recent'] as List)
        Customer.fromJson(c as Map<String, dynamic>),
    ],
  );
}

abstract class DashboardRepository {
  Future<Dashboard> load();
}

class HttpDashboardRepository implements DashboardRepository {
  HttpDashboardRepository(this.dio);
  final Dio dio;

  @override
  Future<Dashboard> load() async {
    try {
      final r = await dio.get('/dashboard');
      return Dashboard.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final remoteDashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => HttpDashboardRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

/// Server totals online, local projection offline (P13).
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final remote = ref.watch(remoteDashboardRepositoryProvider);
  final store = ref.watch(offlineStoreProvider);
  return store == null
      ? remote
      : LocalFirstDashboardRepository(
          remote,
          store,
          ref.read(connectivityProvider.notifier),
        );
});

/// Server totals; refetched whenever the local customer cache changes (after any operation).
final dashboardProvider = FutureProvider<Dashboard>((ref) async {
  await ref.watch(customersProvider.future);
  return ref.read(dashboardRepositoryProvider).load();
});

/// UI 07: what customers owe and the two main actions. No charts.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final d = ref.watch(dashboardProvider);
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    return Scaffold(
      appBar: AppBar(title: Text(l.myShop)),
      body: d.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyState(
          icon: Icons.cloud_off,
          message: ApiError.from(e).message(l),
          action: OutlinedButton(
            onPressed: () => ref.invalidate(dashboardProvider),
            child: Text(l.retry),
          ),
        ),
        data: (d) => RefreshIndicator(
          onRefresh: () => ref.refresh(dashboardProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Two cards side by side: amount owed, then how many customers owe it.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: KColors.primaryDeep,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                l.customersOweMe,
                                style: const TextStyle(color: KColors.white),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: MoneyText(
                                  d.totalOwed,
                                  style: const TextStyle(
                                    color: KColors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Semantics(
                        label: l.debtorsCount(d.debtors),
                        excludeSemantics: true,
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${d.debtors}',
                                  style: const TextStyle(
                                    color: KColors.primaryDeep,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(l.debtorsLabel(d.debtors)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (d.recent.isEmpty) ...[
                Text(l.noCustomersYet, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(l.addFirstCustomer),
                  onPressed: () => context.push('/customers/new'),
                ),
              ] else ...[
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: Text(l.addCredit),
                  onPressed: () => context.push('/pick?mode=credit'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(l.receiveMoney),
                  onPressed: () => context.push('/pick?mode=payment'),
                ),
                const SizedBox(height: 24),
                Text(
                  l.myCustomers,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final c in d.recent)
                  CustomerRow(
                    name: c.name,
                    balance: c.balance,
                    status: profile.statusFor(c.balance),
                    onTap: () =>
                        context.push(flowPath(CustomerFlow.detail, c.id)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
