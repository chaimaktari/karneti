import 'package:dio/dio.dart';

import '../l10n/gen/app_localizations.dart';
import '../money/money.dart';

/// Stable error from the API (Problem Details `code`) or from the network.
class ApiError implements Exception {
  const ApiError(this.code, {this.status, this.data = const {}});

  final String code;
  final int? status;
  final Map<String, dynamic> data;

  static const network = 'NETWORK';

  factory ApiError.from(Object e) {
    if (e is ApiError) return e;
    if (e is DioException) {
      final body = e.response?.data;
      if (body is Map<String, dynamic> && body['code'] is String) {
        return ApiError(
          body['code'] as String,
          status: e.response?.statusCode,
          data: body,
        );
      }
      if (e.response == null) return const ApiError(network);
      return ApiError(
        'HTTP_${e.response!.statusCode}',
        status: e.response!.statusCode,
      );
    }
    return const ApiError('UNKNOWN');
  }

  String message(AppLocalizations l) => switch (code) {
    'BAD_CREDENTIALS' => l.errBadCredentials,
    'LOGIN_TAKEN' => l.errLoginTaken,
    'WEAK_PASSWORD' => l.errWeakPassword,
    'INVALID_LOGIN' => l.errInvalidLogin,
    'PHONE_NOT_SUPPORTED' => l.errPhoneNotSupported,
    'INVALID_CODE' => l.errInvalidCode,
    'RATE_LIMITED' => l.errRateLimited,
    'SESSION_EXPIRED' => l.errSession,
    'ALREADY_REVERSED' => l.alreadyCorrected,
    'REVERSAL_EXCEEDS_BALANCE' => l.cannotCorrect,
    'PAYMENT_EXCEEDS_BALANCE' => l.paymentTooHigh(
      Money.fromJson(data['maxAllowed'] as String).format(),
    ),
    'VERSION_CONFLICT' => l.errVersionConflict,
    'WRONG_PASSWORD' => l.errWrongPassword,
    'FORBIDDEN' => l.errForbidden,
    network => l.errNetwork,
    _ => l.errGeneric,
  };

  @override
  String toString() => 'ApiError($code)';
}
