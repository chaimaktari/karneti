import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/token_store.dart';
import '../../core/sync/offline.dart';
import '../settings/local_lock.dart';
import 'data/auth_repository.dart';

sealed class AuthState {
  const AuthState();
}

class AuthUnknown extends AuthState {
  const AuthUnknown();
}

class SignedOut extends AuthState {
  const SignedOut({this.afterLogout = false});
  final bool afterLogout;
}

class SignedIn extends AuthState {
  const SignedIn(this.me);
  final Me me;
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => HttpAuthRepository(SecureTokenStore()),
);

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthUnknown();
  }

  Future<void> _restore() async {
    try {
      final me = await _repo.restore();
      state = me == null ? const SignedOut() : SignedIn(me);
    } catch (_) {
      state = const SignedOut();
    }
  }

  Future<void> login(String login, String password) async =>
      state = SignedIn(await _repo.login(login, password));

  Future<void> register(String name, String login, String password) async =>
      state = SignedIn(await _repo.register(name, login, password));

  Future<void> refreshMe() async => state = SignedIn(await _repo.me());

  void update(Me me) => state = SignedIn(me);

  Future<void> changePassword(String current, String next) async =>
      state = SignedIn(await _repo.changePassword(current, next));

  /// UI 34 → 35. Needs the server (throws offline, still signed in). On success this device
  /// forgets the account: local copy, outbox (already empty, see UI 33), PIN.
  /// [force] (lock screen: too many PINs, offline window over) signs out locally and keeps the
  /// data, which only this account can open again.
  Future<void> logout({bool force = false}) async {
    try {
      await _repo.logout(force: force);
    } catch (_) {
      if (!force) rethrow;
    }
    if (!force) {
      await ref.read(offlineStoreProvider)?.wipe();
      await ref.read(localLockProvider.notifier).disable();
    }
    state = const SignedOut(afterLogout: true);
  }
}
