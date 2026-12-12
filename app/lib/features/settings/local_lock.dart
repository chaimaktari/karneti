import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Where the PIN verifier and attempt counters live: the OS vault (Keychain, Keystore,
/// DPAPI, libsecret). Never on the Web, where no vault exists: there the lock is not offered
/// and the session stays protected by the server only.
abstract class LockVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureLockVault implements LockVault {
  final _s = const FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class MemoryLockVault implements LockVault {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

abstract class Biometrics {
  Future<bool> available();
  Future<bool> authenticate(String reason);
}

class DeviceBiometrics implements Biometrics {
  final _auth = LocalAuthentication();

  @override
  Future<bool> available() async {
    try {
      return await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final lockVaultProvider = Provider<LockVault>((ref) => SecureLockVault());
final biometricsProvider = Provider<Biometrics>((ref) => DeviceBiometrics());
final lockClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
final lockSupportedProvider = Provider<bool>((ref) => !kIsWeb);

/// PBKDF2-HMAC-SHA256 with a random salt; only "v1:iterations:salt:hash" is stored.
class PinHasher {
  const PinHasher({this.iterations = 100000});
  final int iterations;

  static bool valid(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

  Future<String> hash(String pin) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    return 'v1:$iterations:${base64.encode(salt)}:${base64.encode(await _derive(pin, salt, iterations))}';
  }

  Future<bool> verify(String pin, String stored) async {
    final p = stored.split(':');
    if (p.length != 4 || p[0] != 'v1') return false;
    final expected = base64.decode(p[3]);
    final actual = await _derive(pin, base64.decode(p[2]), int.parse(p[1]));
    var diff = expected.length ^ actual.length;
    for (var i = 0; i < min(expected.length, actual.length); i++) {
      diff |= expected[i] ^ actual[i];
    }
    return diff == 0;
  }

  static Future<List<int>> _derive(String pin, List<int> salt, int it) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: it,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    return key.extractBytes();
  }
}

final pinHasherProvider = Provider<PinHasher>((ref) => const PinHasher());

class LockState {
  const LockState({
    this.loaded = false,
    this.supported = true,
    this.enabled = false,
    this.biometric = false,
    this.locked = false,
    this.failures = 0,
    this.lockedUntil,
  });

  final bool loaded;
  final bool supported;
  final bool enabled;
  final bool biometric;
  final bool locked;
  final int failures;
  final DateTime? lockedUntil;

  LockState copy({
    bool? enabled,
    bool? biometric,
    bool? locked,
    int? failures,
    DateTime? lockedUntil,
    bool clearUntil = false,
  }) => LockState(
    loaded: true,
    supported: supported,
    enabled: enabled ?? this.enabled,
    biometric: biometric ?? this.biometric,
    locked: locked ?? this.locked,
    failures: failures ?? this.failures,
    lockedUntil: clearUntil ? null : lockedUntil ?? this.lockedUntil,
  );
}

sealed class UnlockResult {
  const UnlockResult();
}

class Unlocked extends UnlockResult {
  const Unlocked();
}

class WrongPin extends UnlockResult {
  const WrongPin(this.remaining);

  /// Attempts left before the PIN is erased and a password sign-in is required.
  final int remaining;
}

class Throttled extends UnlockResult {
  const Throttled(this.until);
  final DateTime until;
}

/// Too many wrong PINs: the PIN is erased, the user must sign in with the password.
class PinWiped extends UnlockResult {
  const PinWiped();
}

/// Offline for longer than [LocalLock.offlineUnlockWindow]: an online sign-in is required.
class OfflineExpired extends UnlockResult {
  const OfflineExpired();
}

final localLockProvider = NotifierProvider<LocalLock, LockState>(LocalLock.new);

/// Local screen lock: a convenience on top of the server session, never a replacement.
class LocalLock extends Notifier<LockState> {
  static const _pin = 'karneti.lock.pin';
  static const _bio = 'karneti.lock.biometric';
  static const _failures = 'karneti.lock.failures';
  static const _until = 'karneti.lock.until';
  static const _online = 'karneti.lock.lastOnline';

  static const freeAttempts = 5;
  static const maxAttempts = 10;
  static const firstDelay = Duration(seconds: 30);

  /// How long the PIN alone may unlock without reaching the server (documented in docs/SECURITY_LOCAL.md).
  static const offlineUnlockWindow = Duration(hours: 72);

  LockVault get _vault => ref.read(lockVaultProvider);
  DateTime _now() => ref.read(lockClockProvider)();

  @override
  LockState build() {
    if (!ref.read(lockSupportedProvider)) {
      return const LockState(loaded: true, supported: false);
    }
    Future.microtask(_load);
    return const LockState();
  }

  Future<void> _load() async {
    final pin = await _vault.read(_pin);
    final until = await _vault.read(_until);
    state = LockState(
      loaded: true,
      enabled: pin != null,
      biometric: pin != null && await _vault.read(_bio) == 'true',
      locked: pin != null, // cold start: locked until PIN or biometrics
      failures: int.tryParse(await _vault.read(_failures) ?? '') ?? 0,
      lockedUntil: until == null ? null : DateTime.tryParse(until),
    );
  }

  Future<void> setPin(String pin) async {
    if (!state.supported || !PinHasher.valid(pin)) {
      throw ArgumentError('PIN must be 4 to 6 digits');
    }
    await _vault.write(_pin, await ref.read(pinHasherProvider).hash(pin));
    await _reset();
    await markOnline();
    state = state.copy(enabled: true, locked: false);
  }

  Future<void> disable() async {
    for (final k in [_pin, _bio, _failures, _until]) {
      await _vault.delete(k);
    }
    state = state.copy(
      enabled: false,
      biometric: false,
      locked: false,
      failures: 0,
      clearUntil: true,
    );
  }

  Future<void> setBiometric(bool on) async {
    if (!state.enabled) return;
    await _vault.write(_bio, '$on');
    state = state.copy(biometric: on);
  }

  void lock() {
    if (state.enabled) state = state.copy(locked: true);
  }

  /// Called after each successful contact with the server.
  Future<void> markOnline() =>
      _vault.write(_online, _now().toUtc().toIso8601String());

  Future<bool> offlineUnlockExpired() async {
    final last = DateTime.tryParse(await _vault.read(_online) ?? '');
    return last == null || _now().difference(last) > offlineUnlockWindow;
  }

  Future<UnlockResult> unlock(String pin, {bool online = true}) async {
    final now = _now();
    final until = state.lockedUntil;
    if (until != null && now.isBefore(until)) return Throttled(until);
    if (!online && await offlineUnlockExpired()) return const OfflineExpired();
    final stored = await _vault.read(_pin);
    if (stored == null) return const PinWiped();
    if (await ref.read(pinHasherProvider).verify(pin, stored)) {
      await _reset();
      state = state.copy(locked: false, failures: 0, clearUntil: true);
      return const Unlocked();
    }
    final failures = state.failures + 1;
    await _vault.write(_failures, '$failures');
    if (failures >= maxAttempts) {
      await disable();
      return const PinWiped();
    }
    DateTime? next;
    if (failures >= freeAttempts) {
      next = now.add(firstDelay * (1 << (failures - freeAttempts)));
      await _vault.write(_until, next.toUtc().toIso8601String());
    }
    state = state.copy(failures: failures, lockedUntil: next);
    return next == null ? WrongPin(maxAttempts - failures) : Throttled(next);
  }

  /// A password sign-in proves the user: unlock and clear the attempt counters.
  Future<void> passwordVerified() async {
    await _reset();
    await markOnline();
    state = state.copy(locked: false, failures: 0, clearUntil: true);
  }

  Future<bool> unlockWithBiometrics(String reason) async {
    if (!state.biometric) return false;
    if (!await ref.read(biometricsProvider).authenticate(reason)) return false;
    await _reset();
    state = state.copy(locked: false, failures: 0, clearUntil: true);
    return true;
  }

  Future<void> _reset() async {
    await _vault.delete(_failures);
    await _vault.delete(_until);
  }
}
