import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/gen/app_localizations.dart';
import '../../core/locale/locale_provider.dart';
import '../../core/network/api_error.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/components.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';

const trades = [
  'GROCERY',
  'PRODUCE',
  'CLOTHING',
  'MECHANIC',
  'HARDWARE',
  'OTHER',
];

const _tradeIcons = {
  'GROCERY': Icons.local_grocery_store_outlined,
  'PRODUCE': Icons.eco_outlined,
  'CLOTHING': Icons.checkroom_outlined,
  'MECHANIC': Icons.build_outlined,
  'HARDWARE': Icons.hardware_outlined,
  'OTHER': Icons.storefront_outlined,
};

String tradeLabel(AppLocalizations l, String t) => switch (t) {
  'GROCERY' => l.tradeGROCERY,
  'PRODUCE' => l.tradePRODUCE,
  'CLOTHING' => l.tradeCLOTHING,
  'MECHANIC' => l.tradeMECHANIC,
  'HARDWARE' => l.tradeHARDWARE,
  _ => l.tradeOTHER,
};

abstract class OnboardingRepository {
  Future<void> complete(String trade, String language);
}

class HttpOnboardingRepository implements OnboardingRepository {
  HttpOnboardingRepository(this.dio);
  final Dio dio;

  @override
  Future<void> complete(String trade, String language) async {
    try {
      await dio.post(
        '/onboarding',
        data: {'trade': trade, 'language': language},
      );
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) => HttpOnboardingRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

/// UI 06. Completion is stored server-side: an interrupted onboarding reopens here.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  String? _trade;
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    final l = AppLocalizations.of(context);
    if (_trade == null) {
      setState(() => _error = l.chooseTrade);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final lang = ref.read(localeProvider).languageCode;
      await ref.read(onboardingRepositoryProvider).complete(_trade!, lang);
      await ref.read(authProvider.notifier).refreshMe();
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message(l));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authProvider);
    final name = auth is SignedIn ? auth.me.displayName : '';
    final lang = ref.watch(localeProvider).languageCode;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.welcomeName(name),
                    style: t.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(l.onboardingSubtitle),
                  const SizedBox(height: 24),
                  Text(
                    l.tradeQuestion,
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(l.tradeHelp),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 480 ? 3 : 2;
                      final w = (c.maxWidth - (cols - 1) * 12) / cols;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final tr in trades)
                            SizedBox(
                              width: w,
                              child: _TradeTile(
                                icon: _tradeIcons[tr]!,
                                label: tradeLabel(l, tr),
                                selected: _trade == tr,
                                onTap: () => setState(() {
                                  _trade = tr;
                                  _error = null;
                                }),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    l.languageLabel,
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'fr', label: Text(l.french)),
                      ButtonSegment(value: 'ar', label: Text(l.arabic)),
                    ],
                    selected: {lang},
                    onSelectionChanged: (s) =>
                        ref.read(localeProvider.notifier).set(Locale(s.first)),
                  ),
                  const SizedBox(height: 24),
                  if (_error != null) ...[
                    StatusNotice(kind: NoticeKind.danger, message: _error!),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    onPressed: _busy ? null : _start,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Text(l.start),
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

class _TradeTile extends StatelessWidget {
  const _TradeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? const Color(0xFFD6E9DF) : KColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KSizes.radius),
        side: BorderSide(
          color: selected ? KColors.primary : const Color(0xFFDDE3DF),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(KSizes.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: KColors.primary, size: 32),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle,
                  color: KColors.primary,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
