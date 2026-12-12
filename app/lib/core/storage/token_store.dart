import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Refresh token persistence. Native: OS vault (Keychain/Keystore/DPAPI/libsecret).
/// Web: nothing is stored in JS; the server keeps it in an HttpOnly cookie.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'karneti.refresh';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => kIsWeb ? Future.value() : _storage.read(key: _key);
  @override
  Future<void> write(String token) async {
    if (!kIsWeb) await _storage.write(key: _key, value: token);
  }

  @override
  Future<void> clear() async {
    if (!kIsWeb) await _storage.delete(key: _key);
  }
}

class MemoryTokenStore implements TokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}
