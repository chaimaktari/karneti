import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/gen/app_localizations.dart';
import '../../core/locale/locale_provider.dart';
import '../../core/network/api_error.dart';
import '../../core/sync/offline.dart';
import '../../core/ui/components.dart';
import '../auth/auth_controller.dart';
import '../business/business_profile.dart';
import '../onboarding/onboarding_screen.dart' show trades, tradeLabel;
import 'local_lock.dart';

void _toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// UI 28: account, trade, language, limit, security, backup, sign out. No product menu.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _pickTrade(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final l = AppLocalizations.of(context);
    final picked = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l.tradeLabel),
        children: [
          RadioGroup<String>(
            groupValue: current,
            onChanged: (v) => Navigator.of(c).pop(v),
            child: Column(
              children: [
                for (final t in trades)
                  RadioListTile<String>(
                    value: t,
                    title: Text(tradeLabel(l, t)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null || picked == current || !context.mounted) return;
    try {
      await ref.read(businessProfileProvider.notifier).save(trade: picked);
      if (context.mounted) _toast(context, l.tradeChanged);
    } catch (e) {
      final err = ApiError.from(e);
      if (err.code == 'VERSION_CONFLICT') {
        ref.invalidate(businessProfileProvider);
      }
      if (context.mounted) _toast(context, err.message(l));
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    // UI 33: nothing unsaved may be lost; no destructive way out here.
    while (true) {
      final s = ref.read(outboxSyncProvider);
      if (s.pending + s.rejected == 0) break;
      final details = [
        if (s.pending > 0) l.pendingOps(s.pending),
        if (s.rejected > 0) l.rejectedOps(s.rejected),
      ].join('\n');
      final retry = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(l.logoutBlockedTitle),
          content: Text('${l.logoutBlockedText}\n\n$details'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: Text(l.stayConnected),
            ),
            FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(l.retry),
            ),
          ],
        ),
      );
      if (retry != true || !context.mounted) return;
      await ref.read(outboxSyncProvider.notifier).flush();
      if (!context.mounted) return;
      if (ref.read(outboxSyncProvider).rejected > 0) {
        // Refused operations are resolved on UI 31 (Refaire / Retirer), not by logging out.
        unawaited(context.push('/settings/sync'));
        return;
      }
    }
    // UI 34
    if (!await showConfirmDialog(
          context,
          title: l.logout,
          message: l.logoutConfirm,
          confirmLabel: l.logout,
          destructive: true,
        ) ||
        !context.mounted) {
      return;
    }
    try {
      await ref.read(authProvider.notifier).logout();
    } catch (e) {
      if (!context.mounted) return;
      // Offline: the session cannot be revoked, so lock instead of pretending.
      final lock = ref.read(localLockProvider.notifier);
      final locked = ref.read(localLockProvider).enabled;
      _toast(
        context,
        ApiError.from(e).code == ApiError.network
            ? (locked ? l.logoutOfflineLocked : l.logoutNeedsNetwork)
            : ApiError.from(e).message(l),
      );
      if (locked) lock.lock();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authProvider);
    final profile =
        ref.watch(businessProfileProvider).value ?? BusinessProfile.fallback;
    final lang = ref.watch(localeProvider).languageCode;
    final sync = ref.watch(outboxSyncProvider);
    Widget section(String title) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 20, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        children: [
          section(l.account),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(auth is SignedIn ? auth.me.displayName : ''),
          ),
          ListTile(
            leading: const Icon(Icons.storefront_outlined),
            title: Text(l.tradeLabel),
            subtitle: Text(tradeLabel(l, profile.trade)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickTrade(context, ref, profile.trade),
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(l.languageLabel),
            subtitle: Text(lang == 'ar' ? l.arabic : l.french),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/language'),
          ),
          ListTile(
            leading: const Icon(Icons.speed_outlined),
            title: Text(l.creditLimit),
            subtitle: Text(
              profile.limitEnabled
                  ? '${profile.limitAmount.format()} ${l.currency}'
                  : l.limitOff,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/limit'),
          ),
          section(l.security),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(l.security),
            subtitle: Text(l.changePassword),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/security'),
          ),
          section(l.backup),
          ListTile(
            leading: Icon(
              sync.pending + sync.rejected == 0
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_upload_outlined,
            ),
            title: Text(l.backupText),
            subtitle: Text(
              sync.rejected > 0
                  ? l.rejectedOps(sync.rejected)
                  : sync.pending > 0
                  ? l.pendingOps(sync.pending)
                  : l.allSynced,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/sync'),
          ),
          const Divider(height: 32),
          ListTile(
            leading: Icon(
              Icons.logout,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l.logout,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => _logout(context, ref),
          ),
        ],
      ),
    );
  }
}

/// UI 29: FR / AR, applied at once (RTL), kept on the device and in the business profile.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  Future<void> _choose(BuildContext context, WidgetRef ref, String lang) async {
    ref.read(localeProvider.notifier).set(Locale(lang));
    try {
      await ref.read(businessProfileProvider.notifier).save(language: lang);
      if (ref.read(authProvider) is SignedIn) {
        await ref.read(authProvider.notifier).refreshMe();
      }
      if (context.mounted) {
        _toast(context, AppLocalizations.of(context).languageSaved);
      }
    } catch (e) {
      // The device keeps the choice; the profile catches up on the next change.
      if (context.mounted) {
        _toast(context, ApiError.from(e).message(AppLocalizations.of(context)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.languageTitle)),
      body: RadioGroup<String>(
        groupValue: lang,
        onChanged: (v) {
          if (v != null && v != lang) _choose(context, ref, v);
        },
        child: ListView(
          padding: const EdgeInsets.all(8),
          children: [
            RadioListTile<String>(value: 'fr', title: Text(l.french)),
            RadioListTile<String>(
              value: 'ar',
              title: const Text('العربية'),
              subtitle: Text(l.arabic),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.languageHelp),
            ),
          ],
        ),
      ),
    );
  }
}

/// UI 30: password change (re-authentication with the current one) and local lock.
class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;
  bool? _bioAvailable;

  @override
  void initState() {
    super.initState();
    ref
        .read(biometricsProvider)
        .available()
        .then((v) => mounted ? setState(() => _bioAvailable = v) : null);
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    final l = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .changePassword(_current.text, _next.text);
      await ref.read(localLockProvider.notifier).markOnline();
      _current.clear();
      _next.clear();
      _confirm.clear();
      if (mounted) _toast(context, l.passwordChanged);
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message(l));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleLock(bool on) async {
    final l = AppLocalizations.of(context);
    final lock = ref.read(localLockProvider.notifier);
    if (!on) {
      await lock.disable();
      if (mounted) _toast(context, l.pinDisabled);
      return;
    }
    final pin = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const PinSetupScreen()));
    if (pin == null) return;
    await lock.setPin(pin);
    if (mounted) _toast(context, l.pinEnabled);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lock = ref.watch(localLockProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.security)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l.localLock,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (!lock.supported)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StatusNotice(
                kind: NoticeKind.info,
                message: l.lockUnsupported,
              ),
            )
          else ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.localLock),
              subtitle: Text(l.localLockHelp),
              value: lock.enabled,
              onChanged: lock.loaded ? _toggleLock : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.biometricUnlock),
              subtitle: _bioAvailable == false
                  ? Text(l.biometricUnavailable)
                  : null,
              value: lock.biometric,
              onChanged: lock.enabled && _bioAvailable == true
                  ? (v) => ref.read(localLockProvider.notifier).setBiometric(v)
                  : null,
            ),
          ],
          const Divider(height: 32),
          Text(
            l.changePassword,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _current,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(labelText: l.currentPassword),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? l.passwordField : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _next,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: l.newPassword,
                      helperText: l.passwordRule,
                    ),
                    validator: (v) =>
                        (v == null || v.length < 8) ? l.passwordRule : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l.confirmPassword),
                    validator: (v) =>
                        v != _next.text ? l.passwordsDiffer : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    StatusNotice(kind: NoticeKind.danger, message: _error!),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _changePassword,
                    child: Text(l.changePassword),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Enter then confirm a 4–6 digit PIN; pops it (it is hashed by [LocalLock], never stored).
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _save() {
    final l = AppLocalizations.of(context);
    if (!PinHasher.valid(_pin.text)) {
      setState(() => _error = l.pinRule);
    } else if (_pin.text != _confirm.text) {
      setState(() => _error = l.pinsDiffer);
    } else {
      Navigator.of(context).pop(_pin.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    InputDecoration deco(String label) =>
        InputDecoration(labelText: label, helperText: l.pinRule);
    return Scaffold(
      appBar: AppBar(title: Text(l.choosePin)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: deco(l.choosePin),
          ),
          TextField(
            controller: _confirm,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: deco(l.confirmPin),
          ),
          if (_error != null)
            StatusNotice(kind: NoticeKind.danger, message: _error!),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: Text(l.save)),
        ],
      ),
    );
  }
}

/// Shown over the whole app while the local lock is on.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(localLockProvider).biometric) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometrics());
    }
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _biometrics() async {
    if (!mounted) return;
    await ref
        .read(localLockProvider.notifier)
        .unlockWithBiometrics(AppLocalizations.of(context).unlockReason);
  }

  Future<void> _unlock() async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    final r = await ref.read(localLockProvider.notifier).unlock(_pin.text);
    _pin.clear();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = switch (r) {
        Unlocked() => null,
        WrongPin(:final remaining) => l.wrongPin(remaining),
        Throttled(:final until) => l.pinThrottled(
          until.difference(ref.read(lockClockProvider)()).inSeconds + 1,
        ),
        PinWiped() => l.pinWiped,
        OfflineExpired() => l.offlineExpired,
      };
    });
    if (r is PinWiped || r is OfflineExpired) {
      await ref.read(authProvider.notifier).logout(force: true);
    }
  }

  Future<void> _password() async {
    await ref.read(localLockProvider.notifier).disable();
    await ref.read(authProvider.notifier).logout(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lock = ref.watch(localLockProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  l.unlockTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _pin,
                  obscureText: true,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(labelText: l.enterPin),
                  onSubmitted: (_) => _unlock(),
                ),
                if (_error != null)
                  StatusNotice(kind: NoticeKind.danger, message: _error!),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _unlock,
                  child: Text(l.unlock),
                ),
                if (lock.biometric) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.fingerprint),
                    label: Text(l.useBiometrics),
                    onPressed: _biometrics,
                  ),
                ],
                TextButton(onPressed: _password, child: Text(l.usePassword)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [LockScreen] over the app when the lock is on; re-locks after a minute in background.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  static const relockAfter = Duration(minutes: 1);

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  late final AppLifecycleListener _life;
  DateTime? _hiddenAt;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () => _hiddenAt = ref.read(lockClockProvider)(),
      onShow: () {
        final at = _hiddenAt;
        _hiddenAt = null;
        if (at != null &&
            ref.read(lockClockProvider)().difference(at) >=
                LockGate.relockAfter) {
          ref.read(localLockProvider.notifier).lock();
        }
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (prev, next) {
      if (next is! SignedIn) return;
      final lock = ref.read(localLockProvider.notifier);
      // Signed in with the password (not a silent restore): the lock opens.
      prev is SignedOut ? lock.passwordVerified() : lock.markOnline();
    });
    final locked =
        ref.watch(authProvider) is SignedIn &&
        ref.watch(localLockProvider.select((s) => s.enabled && s.locked));
    return Stack(
      children: [
        // Offstage keeps the app state (open screens, drafts) while locked.
        Offstage(offstage: locked, child: widget.child),
        if (locked)
          Positioned.fill(
            // Own overlay: the gate sits above the app navigator (text field handles need one).
            child: Overlay(
              initialEntries: [
                OverlayEntry(builder: (_) => const LockScreen()),
              ],
            ),
          ),
      ],
    );
  }
}
