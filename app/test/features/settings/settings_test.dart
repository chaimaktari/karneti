import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/features/auth/data/auth_repository.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  group('LocalLock', () {
    late MemoryLockVault vault;
    late DateTime now;
    late ProviderContainer c;

    setUp(() async {
      vault = MemoryLockVault();
      now = DateTime.utc(2026, 12, 12, 9);
      c = ProviderContainer(
        overrides: [
          lockVaultProvider.overrideWithValue(vault),
          lockClockProvider.overrideWithValue(() => now),
          pinHasherProvider.overrideWithValue(const PinHasher(iterations: 10)),
          biometricsProvider.overrideWithValue(FakeBiometrics()),
        ],
      );
      c.read(localLockProvider);
      await Future<void>.delayed(Duration.zero);
    });
    tearDown(() => c.dispose());

    LocalLock lock() => c.read(localLockProvider.notifier);

    test('PIN is never stored in clear and must be 4–6 digits', () async {
      expect(() => lock().setPin('12a4'), throwsArgumentError);
      expect(() => lock().setPin('123'), throwsArgumentError);
      await lock().setPin('2580');
      final stored = vault.values['karneti.lock.pin']!;
      expect(stored, startsWith('v1:10:'));
      expect(stored, isNot(contains('2580')));
      expect(
        await const PinHasher(iterations: 10).verify('2580', stored),
        isTrue,
      );
      expect(
        await const PinHasher(iterations: 10).verify('2581', stored),
        isFalse,
      );
    });

    test('wrong PINs: countdown, growing delay, then wipe', () async {
      await lock().setPin('2580');
      lock().lock();
      for (var i = 1; i <= 4; i++) {
        expect(
          await lock().unlock('0000'),
          isA<WrongPin>().having((r) => r.remaining, 'remaining', 10 - i),
        );
      }
      final t5 = await lock().unlock('0000');
      expect(t5, isA<Throttled>());
      expect((t5 as Throttled).until, now.add(const Duration(seconds: 30)));
      // Even the right PIN is refused while throttled.
      expect(await lock().unlock('2580'), isA<Throttled>());
      now = now.add(const Duration(seconds: 31));
      final t6 = await lock().unlock('0000') as Throttled;
      expect(t6.until, now.add(const Duration(seconds: 60)));
      // Counters survive a restart (kept in the vault).
      expect(vault.values['karneti.lock.failures'], '6');
      for (var i = 7; i <= 9; i++) {
        now = now.add(const Duration(hours: 1));
        expect(await lock().unlock('0000'), isA<Throttled>());
      }
      now = now.add(const Duration(hours: 1));
      expect(await lock().unlock('0000'), isA<PinWiped>());
      expect(c.read(localLockProvider).enabled, isFalse);
      expect(vault.values, isNot(contains('karneti.lock.pin')));
    });

    test('right PIN unlocks and resets the counters', () async {
      await lock().setPin('2580');
      lock().lock();
      await lock().unlock('1111');
      expect(await lock().unlock('2580'), isA<Unlocked>());
      expect(c.read(localLockProvider).locked, isFalse);
      expect(c.read(localLockProvider).failures, 0);
      expect(vault.values, isNot(contains('karneti.lock.failures')));
    });

    test(
      'offline unlock is limited to 72 h since the last server contact',
      () async {
        await lock().setPin('2580');
        lock().lock();
        now = now.add(const Duration(hours: 71));
        expect(await lock().unlock('2580', online: false), isA<Unlocked>());
        lock().lock();
        now = now.add(const Duration(hours: 2));
        expect(
          await lock().unlock('2580', online: false),
          isA<OfflineExpired>(),
        );
        expect(await lock().unlock('2580'), isA<Unlocked>());
      },
    );

    test('cold start is locked when a PIN exists', () async {
      await lock().setPin('2580');
      final again = ProviderContainer(
        overrides: [
          lockVaultProvider.overrideWithValue(vault),
          lockClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(again.dispose);
      again.read(localLockProvider);
      await Future<void>.delayed(Duration.zero);
      expect(again.read(localLockProvider).locked, isTrue);
    });
  });

  testWidgets('UI 28 shows only the essential settings', (t) async {
    final h = Harness();
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    for (final s in [
      'Compte',
      'Nassim',
      'Métier',
      'Épicerie',
      'Langue',
      'Plafond global',
      '100,000 DT',
      'Sécurité',
      'Sauvegarde',
      'Se déconnecter',
    ]) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.textContaining('Produit'), findsNothing);
    expect(find.textContaining('Stock'), findsNothing);
  });

  testWidgets('trade change is saved, notes untouched', (t) async {
    final h = Harness();
    await h.pump(t, size: const Size(390, 1200), at: '/settings');
    await t.tap(find.text('Métier'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mécanique'));
    await t.pumpAndSettle();
    expect(h.business.updates.single, 'null:null:null:MECHANIC');
    expect(
      find.text('Métier enregistré. Vos notes ne changent pas.'),
      findsOneWidget,
    );
    expect(find.text('Mécanique'), findsOneWidget);
  });

  testWidgets(
    'UI 29: Arabic switches to RTL, is saved and survives a restart',
    (t) async {
      final h = Harness();
      await h.pump(t, at: '/settings/language');
      // What the server returns once the profile says Arabic.
      h.auth.me_ = const Me(
        userId: 'u1',
        displayName: 'Nassim',
        businessId: 'b1',
        onboarded: true,
        language: 'ar',
      );
      await t.tap(find.text('العربية'));
      await t.pumpAndSettle();
      expect(
        Directionality.of(t.element(find.text('العربية').first)),
        TextDirection.rtl,
      );
      expect(h.business.updates.single, 'null:null:ar');

      // Restart before sign-in completes: the device remembers Arabic.
      final again = Harness()..prefs = {'karneti.locale': 'ar'};
      again.auth.restored = null;
      await again.pump(t);
      expect(
        Directionality.of(t.element(find.byType(Scaffold).first)),
        TextDirection.rtl,
      );
    },
  );

  testWidgets('UI 30: wrong current password is reported', (t) async {
    final h = Harness();
    await h.pump(t, size: const Size(390, 1200), at: '/settings/security');
    h.auth.failWith = const ApiError('WRONG_PASSWORD', status: 400);
    await t.enterText(find.byType(TextFormField).at(0), 'faux-mdp');
    await t.enterText(find.byType(TextFormField).at(1), 'nouveau-mdp');
    await t.enterText(find.byType(TextFormField).at(2), 'nouveau-mdp');
    await t.tap(find.widgetWithText(FilledButton, 'Changer le mot de passe'));
    await t.pumpAndSettle();
    expect(find.text('Mot de passe actuel incorrect.'), findsOneWidget);

    h.auth.failWith = null;
    await t.enterText(find.byType(TextFormField).at(0), 'motdepasse1');
    await t.tap(find.widgetWithText(FilledButton, 'Changer le mot de passe'));
    await t.pumpAndSettle();
    expect(h.auth.calls.last, 'change:motdepasse1:nouveau-mdp');
    expect(
      find.text('Mot de passe changé. Les autres appareils sont déconnectés.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'UI 30: PIN lock on, wrong then right PIN, biometrics unavailable',
    (t) async {
      final h = Harness();
      await h.pump(t, size: const Size(390, 1200), at: '/settings/security');
      expect(
        find.text('Biométrie indisponible sur cet appareil.'),
        findsOneWidget,
      );
      await t.tap(find.text('Verrouillage de l’application').last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(0), '2580');
      await t.enterText(find.byType(TextField).at(1), '2581');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('Les codes ne correspondent pas'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(1), '2580');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('Verrouillage activé.'), findsOneWidget);
      expect(h.vault.values['karneti.lock.pin'], isNot(contains('2580')));

      h.container.read(localLockProvider.notifier).lock();
      await t.pumpAndSettle();
      expect(find.text('Karneti est verrouillé'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '1111');
      await t.tap(find.text('Déverrouiller'));
      await t.pumpAndSettle();
      expect(find.text('Code incorrect. 9 essais restants.'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '2580');
      await t.tap(find.text('Déverrouiller'));
      await t.pumpAndSettle();
      expect(find.text('Karneti est verrouillé'), findsNothing);
      expect(find.text('Sécurité'), findsWidgets, reason: 'state kept');
    },
  );

  testWidgets('biometric unlock when available', (t) async {
    final h = Harness()..biometrics.isAvailable = true;
    await h.pump(t, size: const Size(390, 1200), at: '/settings/security');
    final lock = h.container.read(localLockProvider.notifier);
    await lock.setPin('2580');
    await t.pumpAndSettle();
    await t.tap(find.text('Déverrouiller par empreinte ou visage'));
    await t.pumpAndSettle();
    lock.lock();
    await t.pumpAndSettle();
    expect(h.biometrics.prompts, 1, reason: 'prompted on lock');
    expect(find.text('Karneti est verrouillé'), findsNothing);
  });

  testWidgets('too many PINs signs out', (t) async {
    final h = Harness();
    await h.pump(t, at: '/settings');
    final lock = h.container.read(localLockProvider.notifier);
    await lock.setPin('2580');
    h.vault.values['karneti.lock.failures'] = '9';
    h.container.invalidate(localLockProvider);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '0000');
    await t.tap(find.text('Déverrouiller'));
    await t.pumpAndSettle();
    expect(h.auth.calls, contains('logout:force'));
    expect(find.text('Karneti est verrouillé'), findsNothing);
  });

  testWidgets('UI 38 from settings: alerts recalculated at once', (t) async {
    final h = Harness(customers: [cust('a', 'Ahmed', '75')]);
    await h.pump(t, size: const Size(390, 1000), at: '/customers');
    expect(find.text('Attention : plafond proche'), findsNothing);
    h.router.go('/settings');
    await t.pumpAndSettle();
    await t.tap(find.text('Plafond global'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '80');
    await t.pump();
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(find.text('80,000 DT'), findsOneWidget);
    h.router.go('/customers');
    await t.pumpAndSettle();
    expect(find.text('Attention : plafond proche'), findsOneWidget);
  });
}
