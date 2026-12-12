import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/core/sync/offline.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';

/// Outbox state under test control; flush() "sends" when [online].
class ScriptedSync extends OutboxSync {
  ScriptedSync(this.initial);
  SyncState initial;
  bool online = false;
  int flushes = 0;

  @override
  SyncState build() => initial;

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> flush() async {
    flushes++;
    if (online) state = SyncState(rejected: state.rejected);
    return state.pending == 0;
  }
}

void main() {
  Future<Harness> open(
    WidgetTester t,
    SyncState s, [
    ScriptedSync? sync,
  ]) async {
    final scripted = sync ?? ScriptedSync(s);
    final h = Harness(extra: [outboxSyncProvider.overrideWith(() => scripted)]);
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    await t.tap(find.text('Se déconnecter'));
    await t.pumpAndSettle();
    return h;
  }

  testWidgets('UI 34: cancel keeps the session', (t) async {
    final h = await open(t, const SyncState());
    expect(find.text('Se déconnecter de cet appareil ?'), findsOneWidget);
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(h.auth.calls, isNot(contains('logout')));
    expect(h.container.read(authProvider), isA<SignedIn>());
  });

  testWidgets('UI 34 → 35: normal logout revokes and says goodbye', (t) async {
    final h = await open(t, const SyncState());
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(h.auth.calls, contains('logout'));
    expect(h.container.read(authProvider), isA<SignedOut>());
    expect(h.location, startsWith('/login'));
  });

  testWidgets(
    'UI 33: 2 pending operations block logout, no destructive button',
    (t) async {
      final h = await open(t, const SyncState(pending: 2));
      expect(find.text('Pas encore sauvegardé'), findsOneWidget);
      expect(find.text('2 opérations en attente d’envoi'), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'Se déconnecter'), findsNothing);
      await t.tap(find.text('Rester connecté'));
      await t.pumpAndSettle();
      expect(h.auth.calls, isNot(contains('logout')));
      expect(h.container.read(authProvider), isA<SignedIn>());
    },
  );

  testWidgets('UI 33 → retry succeeds → UI 34', (t) async {
    final sync = ScriptedSync(const SyncState(pending: 1));
    final h = await open(t, const SyncState(), sync);
    sync.online = true; // the network comes back while the dialog is open
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(sync.flushes, greaterThanOrEqualTo(1));
    expect(find.text('Se déconnecter de cet appareil ?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(h.container.read(authProvider), isA<SignedOut>());
  });

  testWidgets(
    'UI 33: retry offline keeps asking (audio or ops still pending)',
    (t) async {
      final sync = ScriptedSync(const SyncState(pending: 1));
      final h = await open(t, const SyncState(), sync);
      await t.tap(find.text('Réessayer'));
      await t.pumpAndSettle();
      expect(find.text('Pas encore sauvegardé'), findsOneWidget);
      await t.tap(find.text('Rester connecté'));
      await t.pumpAndSettle();
      expect(h.container.read(authProvider), isA<SignedIn>());
    },
  );

  testWidgets('unresolved rejection sends to UI 31, never logs out', (t) async {
    final sync = ScriptedSync(const SyncState(rejected: 1));
    final h = await open(t, const SyncState(), sync);
    sync.online = true;
    expect(find.text('1 opération refusée par le serveur'), findsWidgets);
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(h.location, '/settings/sync');
    expect(h.container.read(authProvider), isA<SignedIn>());
  });

  testWidgets('no network: session kept and app locked when a PIN exists', (
    t,
  ) async {
    final scripted = ScriptedSync(const SyncState());
    final h = Harness(extra: [outboxSyncProvider.overrideWith(() => scripted)])
      ..auth.failWith = const ApiError(ApiError.network);
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    await h.container.read(localLockProvider.notifier).setPin('2580');
    await t.tap(find.text('Se déconnecter'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(h.container.read(authProvider), isA<SignedIn>());
    expect(h.container.read(localLockProvider).locked, isTrue);
    expect(h.auth.calls, contains('logout'));
  });

  testWidgets('no network and no PIN: says Internet is needed', (t) async {
    final scripted = ScriptedSync(const SyncState());
    final h = Harness(extra: [outboxSyncProvider.overrideWith(() => scripted)])
      ..auth.failWith = const ApiError(ApiError.network);
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    await t.tap(find.text('Se déconnecter'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(
      find.text('Connexion Internet requise pour se déconnecter.'),
      findsOneWidget,
    );
    expect(h.container.read(authProvider), isA<SignedIn>());
  });

  testWidgets('logout clears the PIN for the next person', (t) async {
    final h = Harness(
      extra: [
        outboxSyncProvider.overrideWith(() => ScriptedSync(const SyncState())),
      ],
    );
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    await h.container.read(localLockProvider.notifier).setPin('2580');
    await t.pumpAndSettle();
    await t.tap(find.text('Se déconnecter'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await t.pumpAndSettle();
    expect(h.vault.values.keys.where((k) => k.contains('pin')), isEmpty);
    expect(h.container.read(localLockProvider).enabled, isFalse);
  });
}
