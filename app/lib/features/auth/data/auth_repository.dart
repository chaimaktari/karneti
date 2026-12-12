import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/token_store.dart';

class Me {
  const Me({
    required this.userId,
    required this.displayName,
    required this.businessId,
    required this.onboarded,
    this.trade,
    this.language,
  });

  final String userId;
  final String displayName;
  final String businessId;
  final bool onboarded;
  final String? trade;
  final String? language;

  factory Me.fromJson(Map<String, dynamic> j) => Me(
    userId: j['userId'] as String,
    displayName: j['displayName'] as String,
    businessId: j['businessId'] as String,
    onboarded: j['onboarded'] as bool,
    trade: j['trade'] as String?,
    language: j['language'] as String?,
  );
}

abstract class AuthRepository {
  Future<Me?> restore();
  Future<Me> login(String login, String password);
  Future<Me> register(String name, String login, String password);
  Future<void> forgot(String login);
  Future<void> reset(String login, String code, String newPassword);

  /// Revokes this session on the server. Without network it throws and keeps the session,
  /// unless [force]: then only this device forgets it (the server session expires on its own).
  Future<void> logout({bool force = false});
  Future<Me> me();

  /// Other devices are signed out; this one receives a fresh session.
  Future<Me> changePassword(String current, String next);
}

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this.store, {Dio? dio}) {
    client = ApiClient(dio: dio, refresh: _refresh);
  }

  final TokenStore store;
  late final ApiClient client;
  final _deviceId = const Uuid().v4();
  static final _noAuth = Options(extra: {'noAuth': true});

  Dio get dio => client.dio;

  Future<Me> _accept(Response<dynamic> r) async {
    final j = r.data as Map<String, dynamic>;
    client.accessToken = j['accessToken'] as String;
    final refresh = j['refreshToken'] as String?;
    if (refresh != null) await store.write(refresh);
    return Me.fromJson(j['me'] as Map<String, dynamic>);
  }

  Future<bool> _refresh() async {
    final token = await store.read();
    try {
      final r = await dio.post(
        '/auth/refresh',
        data: token == null ? null : {'refreshToken': token},
        options: _noAuth,
      );
      await _accept(r);
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await store.clear();
        client.accessToken = null;
      }
      return false;
    }
  }

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<Me?> restore() async => await client.refreshOnce() ? await me() : null;

  @override
  Future<Me> login(String login, String password) => _call(
    () async => _accept(
      await dio.post(
        '/auth/login',
        data: {'login': login, 'password': password, 'deviceId': _deviceId},
        options: _noAuth,
      ),
    ),
  );

  @override
  Future<Me> register(String name, String login, String password) => _call(
    () async => _accept(
      await dio.post(
        '/auth/register',
        data: {
          'displayName': name,
          'login': login,
          'password': password,
          'deviceId': _deviceId,
        },
        options: _noAuth,
      ),
    ),
  );

  @override
  Future<void> forgot(String login) => _call(
    () => dio.post(
      '/auth/password/forgot',
      data: {'login': login},
      options: _noAuth,
    ),
  );

  @override
  Future<void> reset(String login, String code, String newPassword) => _call(
    () => dio.post(
      '/auth/password/reset',
      data: {'login': login, 'code': code, 'newPassword': newPassword},
      options: _noAuth,
    ),
  );

  @override
  Future<void> logout({bool force = false}) async {
    final token = await store.read();
    try {
      await dio.post(
        '/auth/logout',
        data: token == null ? null : {'refreshToken': token},
        options: _noAuth,
      );
    } catch (e) {
      final err = ApiError.from(e);
      // 401: the server already closed it. Anything else: not revoked, keep the session.
      if (!force && err.status != 401) throw err;
    }
    await store.clear();
    client.accessToken = null;
  }

  @override
  Future<Me> changePassword(String current, String next) => _call(
    () async => _accept(
      await dio.post(
        '/auth/password/change',
        data: {
          'currentPassword': current,
          'newPassword': next,
          'deviceId': _deviceId,
        },
      ),
    ),
  );

  @override
  Future<Me> me() => _call(
    () async =>
        Me.fromJson((await dio.get('/auth/me')).data as Map<String, dynamic>),
  );
}
