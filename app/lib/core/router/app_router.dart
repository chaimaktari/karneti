import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../sync/sync_screen.dart';
import '../theme/app_theme.dart';
import '../ui/design_preview.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/credits/data/ledger_repository.dart';
import '../../features/credits/presentation/credit_screens.dart';
import '../../features/credits/presentation/payment_screens.dart';
import '../../features/home/home_screen.dart';
import '../../features/customers/presentation/customer_screens.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/settings/settings_screens.dart';
import '../../features/statements/statement_screen.dart';

/// Route map. Business screens are placeholders until their module lands.
abstract final class Routes {
  static const home = '/home';
  static const customers = '/customers';
  static const settings = '/settings';
  static const designPreview = '/design-preview';
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const forgot = '/forgot';
  static const reset = '/reset';
  static const onboarding = '/onboarding';
  static const public = {login, register, forgot, reset};
}

/// Pure redirect rule, unit-testable.
String? authRedirect(AuthState auth, Uri uri) {
  final path = uri.path;
  if (path == Routes.designPreview) return null;
  switch (auth) {
    case AuthUnknown():
      return path == Routes.splash ? null : Routes.splash;
    case SignedOut(:final afterLogout):
      if (Routes.public.contains(path)) return null;
      return afterLogout ? '${Routes.login}?out=1' : Routes.login;
    case SignedIn(:final me):
      if (!me.onboarded) {
        return path == Routes.onboarding ? null : Routes.onboarding;
      }
      if (path == Routes.splash ||
          path == Routes.onboarding ||
          Routes.public.contains(path)) {
        return Routes.home;
      }
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ValueNotifier<AuthState>(ref.read(authProvider));
  ref.listen(authProvider, (_, next) => auth.value = next);
  ref.onDispose(auth.dispose);
  return buildRouter(auth: auth);
});

GoRouter buildRouter({
  ValueListenable<AuthState>? auth,
  bool enablePreview = kDebugMode,
}) => GoRouter(
  initialLocation: Routes.home,
  refreshListenable: auth,
  redirect: auth == null
      ? null
      : (context, state) => authRedirect(auth.value, state.uri),
  routes: [
    GoRoute(path: Routes.splash, builder: (c, s) => const SplashScreen()),
    GoRoute(
      path: Routes.login,
      builder: (c, s) => LoginScreen(
        afterLogout: s.uri.queryParameters['out'] == '1',
        notice: s.uri.queryParameters['reset'] == '1'
            ? AppLocalizations.of(c).resetDone
            : null,
      ),
    ),
    GoRoute(path: Routes.register, builder: (c, s) => const RegisterScreen()),
    GoRoute(path: Routes.forgot, builder: (c, s) => const ForgotScreen()),
    GoRoute(
      path: Routes.reset,
      builder: (c, s) => ResetScreen(login: s.extra as String? ?? ''),
    ),
    GoRoute(
      path: Routes.onboarding,
      builder: (c, s) => const OnboardingScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AdaptiveShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: Routes.home, builder: (c, s) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.customers,
              builder: (c, s) => const CustomersScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.settings,
              builder: (c, s) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/customers/new',
      builder: (c, s) =>
          CustomerFormScreen(then: parseFlow(s.uri.queryParameters['then'])),
    ),
    GoRoute(
      path: '/pick',
      builder: (c, s) =>
          PickCustomerScreen(flow: parseFlow(s.uri.queryParameters['mode'])),
    ),
    GoRoute(
      path: '/customers/:id',
      builder: (c, s) => CustomerDetailScreen(
        id: s.pathParameters['id']!,
        history: RecentEntries(customerId: s.pathParameters['id']!),
      ),
      routes: [
        GoRoute(
          path: 'credit',
          builder: (c, s) => CreditScreen(customerId: s.pathParameters['id']!),
          routes: [
            GoRoute(
              path: 'done',
              builder: (c, s) => OperationDoneScreen(
                customerId: s.pathParameters['id']!,
                result: s.extra! as LedgerResult,
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'entries/:entryId',
          builder: (c, s) => EntryDetailScreen(
            customerId: s.pathParameters['id']!,
            entryId: s.pathParameters['entryId']!,
          ),
          routes: [
            GoRoute(
              path: 'correct',
              builder: (c, s) => CorrectionScreen(
                customerId: s.pathParameters['id']!,
                entryId: s.pathParameters['entryId']!,
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'history',
          builder: (c, s) => HistoryScreen(customerId: s.pathParameters['id']!),
        ),
        GoRoute(
          path: 'statement',
          builder: (c, s) =>
              StatementScreen(customerId: s.pathParameters['id']!),
        ),
        GoRoute(
          path: 'payment',
          builder: (c, s) => PaymentScreen(customerId: s.pathParameters['id']!),
          routes: [
            GoRoute(
              path: 'done',
              builder: (c, s) => OperationDoneScreen(
                customerId: s.pathParameters['id']!,
                result: s.extra! as LedgerResult,
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(path: '/settings/limit', builder: (c, s) => const LimitScreen()),
    GoRoute(
      path: '/settings/language',
      builder: (c, s) => const LanguageScreen(),
    ),
    GoRoute(path: '/settings/sync', builder: (c, s) => const SyncScreen()),
    GoRoute(
      path: '/settings/security',
      builder: (c, s) => const SecurityScreen(),
    ),
    if (enablePreview)
      GoRoute(
        path: Routes.designPreview,
        builder: (context, state) => const DesignPreview(),
      ),
  ],
);

/// Bottom bar below 840 dp, navigation rail from 840 dp.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final items = [
      (Icons.home_outlined, Icons.home, l.tabHome),
      (Icons.people_outline, Icons.people, l.tabCustomers),
      (Icons.settings_outlined, Icons.settings, l.tabSettings),
    ];
    void go(int i) =>
        shell.goBranch(i, initialLocation: i == shell.currentIndex);
    final wide = MediaQuery.sizeOf(context).width >= KSizes.railBreakpoint;
    if (wide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: go,
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    l.appTitle,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: KColors.primaryDeep,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                destinations: [
                  for (final (icon, selected, label) in items)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: Text(label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    const SyncBanner(),
                    Expanded(child: shell),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SyncBanner(),
            Expanded(child: shell),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: go,
        destinations: [
          for (final (icon, selected, label) in items)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: label,
            ),
        ],
      ),
    );
  }
}
