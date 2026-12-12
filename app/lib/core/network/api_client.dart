import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Dio with bearer auth and single-flight refresh: concurrent 401s share one
/// refresh call, then each request is retried once.
class ApiClient {
  ApiClient({Dio? dio, required this.refresh})
    : dio = dio ?? Dio(BaseOptions(baseUrl: '$apiBaseUrl/api/v1')) {
    this.dio.options
      ..connectTimeout = const Duration(seconds: 10)
      ..receiveTimeout = const Duration(seconds: 20)
      ..extra['withCredentials'] = kIsWeb;
    if (kIsWeb) this.dio.options.headers['X-Karneti-Client'] = 'web';
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          final t = accessToken;
          if (t != null && o.extra['noAuth'] != true) {
            o.headers['Authorization'] = 'Bearer $t';
          }
          h.next(o);
        },
        onError: (e, h) async {
          final o = e.requestOptions;
          if (e.response?.statusCode != 401 ||
              o.extra['noAuth'] == true ||
              o.extra['retried'] == true) {
            return h.next(e);
          }
          final ok = await refreshOnce();
          if (!ok) return h.next(e);
          o.extra['retried'] = true;
          o.headers['Authorization'] = 'Bearer $accessToken';
          try {
            h.resolve(await this.dio.fetch(o));
          } on DioException catch (e2) {
            h.next(e2);
          }
        },
      ),
    );
  }

  final Dio dio;

  /// Performs the refresh, sets [accessToken]; returns false if the session is gone.
  final Future<bool> Function() refresh;
  String? accessToken;
  Completer<bool>? _inFlight;

  Future<bool> refreshOnce() {
    if (_inFlight != null) return _inFlight!.future;
    final c = _inFlight = Completer<bool>();
    refresh()
        .then(c.complete, onError: (_) => c.complete(false))
        .whenComplete(() => _inFlight = null);
    return c.future;
  }
}
