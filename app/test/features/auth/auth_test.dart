import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/network/api_client.dart';
import 'package:karneti/core/storage/local_db.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/core/router/app_router.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/auth/data/auth_repository.dart';
import 'package:karneti/main.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';

Future<FakeAuthRepository> pumpApp(
  WidgetTester t,
  FakeAuthRepository repo,
) async {
  t.view.physicalSize = const Size(390, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        localDbProvider.overrideWithValue(null),
        lockVaultProvider.overrideWithValue(MemoryLockVault()),
      ],
      child: const KarnetiApp(),
    ),
  );
  await t.pumpAndSettle();
  return repo;
}

/// Answers 401 until the token is "fresh", counts refreshes.
class _Adapter implements HttpClientAdapter {
  int calls = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls++;
    final ok = o.headers['Authorization'] == 'Bearer fresh';
    return ResponseBody.fromString(
      jsonEncode({'ok': ok}),
      ok ? 200 : 401,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('authRedirect', () {
    const notOnboarded = Me(
      userId: 'u',
      displayName: 'N',
      businessId: 'b',
      onboarded: false,
    );
    test('rules', () {
      expect(authRedirect(const AuthUnknown(), Uri.parse('/home')), '/splash');
      expect(authRedirect(const SignedOut(), Uri.parse('/home')), '/login');
      expect(
        authRedirect(const SignedOut(afterLogout: true), Uri.parse('/home')),
        '/login?out=1',
      );
      expect(authRedirect(const SignedOut(), Uri.parse('/forgot')), isNull);
      expect(
        authRedirect(const SignedIn(notOnboarded), Uri.parse('/home')),
        '/onboarding',
      );
      expect(
        authRedirect(const SignedIn(testMe), Uri.parse('/login')),
        '/home',
      );
      expect(
        authRedirect(const SignedIn(testMe), Uri.parse('/customers')),
        isNull,
      );
    });
  });

  test('concurrent 401s trigger a single refresh, then retry', () async {
    var refreshes = 0;
    late ApiClient client;
    client = ApiClient(
      dio: Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = _Adapter(),
      refresh: () async {
        refreshes++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        client.accessToken = 'fresh';
        return true;
      },
    );
    client.accessToken = 'stale';
    final results = await Future.wait([
      client.dio.get('/a'),
      client.dio.get('/b'),
      client.dio.get('/c'),
    ]);
    expect(refreshes, 1);
    expect(results.every((r) => r.statusCode == 200), isTrue);
  });

  testWidgets('UI 02: empty form shows required errors, no call', (t) async {
    final repo = await pumpApp(t, FakeAuthRepository());
    expect(find.text('Bon retour !'), findsOneWidget);
    await t.tap(find.text('Se connecter'));
    await t.pumpAndSettle();
    expect(find.text('Champ obligatoire'), findsNWidgets(2));
    expect(repo.calls, isEmpty);
  });

  testWidgets('UI 02: network error is shown, then success opens the shell', (
    t,
  ) async {
    final repo = await pumpApp(
      t,
      FakeAuthRepository(failWith: const ApiError(ApiError.network)),
    );
    await t.enterText(find.byType(TextFormField).at(0), 'nassim@example.test');
    await t.enterText(find.byType(TextFormField).at(1), 'motdepasse1');
    await t.tap(find.text('Se connecter'));
    await t.pumpAndSettle();
    expect(
      find.text('Pas de connexion au serveur. Vérifiez Internet.'),
      findsOneWidget,
    );

    repo.failWith = null;
    await t.tap(find.text('Se connecter'));
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('UI 02: password visibility toggle', (t) async {
    await pumpApp(t, FakeAuthRepository());
    EditableText pwd() =>
        t.widget<EditableText>(find.byType(EditableText).at(1));
    expect(pwd().obscureText, isTrue);
    await t.tap(find.byTooltip('Afficher le mot de passe'));
    await t.pump();
    expect(pwd().obscureText, isFalse);
  });

  testWidgets(
    'UI 03: mismatched confirmation blocks signup; then signup goes to onboarding',
    (t) async {
      final repo = await pumpApp(
        t,
        FakeAuthRepository(
          me_: const Me(
            userId: 'u',
            displayName: 'N',
            businessId: 'b',
            onboarded: false,
          ),
        ),
      );
      await t.tap(find.text('Créer un compte'));
      await t.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await t.enterText(fields.at(0), 'Nassim');
      await t.enterText(fields.at(1), 'nassim@example.test');
      await t.enterText(fields.at(2), 'motdepasse1');
      await t.enterText(fields.at(3), 'autre');
      await t.tap(find.text('Créer mon compte'));
      await t.pumpAndSettle();
      expect(
        find.text('Les mots de passe ne correspondent pas'),
        findsOneWidget,
      );
      expect(repo.calls, isEmpty);

      await t.enterText(fields.at(3), 'motdepasse1');
      await t.tap(find.text('Créer mon compte'));
      await t.pumpAndSettle();
      expect(repo.calls, ['register:nassim@example.test']);
    },
  );

  testWidgets('UI 04→05: forgot then reset with server error', (t) async {
    final repo = await pumpApp(t, FakeAuthRepository());
    await t.tap(find.text('Mot de passe oublié ?'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), 'nassim@example.test');
    await t.tap(find.text('Envoyer le code'));
    await t.pumpAndSettle();
    expect(find.text('Choisir un mot de passe'), findsOneWidget);

    repo.failWith = const ApiError('INVALID_CODE');
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(0), '123456');
    await t.enterText(fields.at(1), 'nouveau-mdp');
    await t.enterText(fields.at(2), 'nouveau-mdp');
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(find.text('Code invalide ou expiré.'), findsOneWidget);
    expect(repo.calls, contains('reset:nassim@example.test:123456'));
  });

  testWidgets('UI 35: after logout the login screen says goodbye', (t) async {
    final repo = await pumpApp(t, FakeAuthRepository(restored: testMe));
    final container = ProviderScope.containerOf(
      t.element(find.byType(NavigationBar)),
    );
    unawaited(container.read(authProvider.notifier).logout());
    await t.pumpAndSettle();
    expect(find.text('À bientôt !'), findsOneWidget);
    expect(repo.calls, contains('logout'));
  });
}
