import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n/gen/app_localizations.dart';
import 'core/network/api_client.dart';
import 'core/locale/locale_provider.dart';
import 'core/router/app_router.dart';
import 'core/sync/sync_screen.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/settings/settings_screens.dart';
import 'features/statements/statement_repository.dart';

void main() {
  // Staging/prod builds must point at an HTTPS server: flutter build ... --dart-define=API_BASE_URL=https://...
  if (kReleaseMode && !apiBaseUrl.startsWith('https://')) {
    throw StateError('Release build without an HTTPS API_BASE_URL');
  }
  runApp(const ProviderScope(child: KarnetiApp()));
}

class KarnetiApp extends ConsumerWidget {
  const KarnetiApp({super.key, this.router});

  final GoRouter? router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Arabic UI keeps Western digits (0-9) everywhere, dates and PDFs included (merchant's choice).
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    // The business language (server profile) drives the UI language on any device.
    ref.listen(authProvider, (_, next) {
      if (next is SignedOut) clearStatementCache();
      final lang = next is SignedIn ? next.me.language : null;
      if (lang == 'fr' || lang == 'ar') {
        ref.read(localeProvider.notifier).set(Locale(lang!));
      }
    });
    final locale = ref.watch(localeProvider);
    final GoRouter goRouter = router ?? ref.watch(routerProvider);
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      theme: buildTheme(arabic: locale.languageCode == 'ar'),
      routerConfig: goRouter,
      // Desktop/Web: Escape = the back button (dialogs and sheets close first, as usual).
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.escape): const _BackIntent(),
      },
      actions: {
        ...WidgetsApp.defaultActions,
        _BackIntent: CallbackAction<_BackIntent>(
          onInvoke: (_) => goRouter.canPop() ? goRouter.pop() : null,
        ),
      },
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, child) => SyncRunner(child: LockGate(child: child!)),
    );
  }
}

class _BackIntent extends Intent {
  const _BackIntent();
}
