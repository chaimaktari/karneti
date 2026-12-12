import 'package:dio/dio.dart';

import '../../core/sync/offline.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money/money.dart';
import '../../core/network/api_error.dart';
import '../../core/ui/components.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';

class BusinessProfile {
  const BusinessProfile({
    required this.trade,
    required this.language,
    required this.limitEnabled,
    required this.limitAmount,
    required this.version,
  });

  final String trade;
  final String language;
  final bool limitEnabled;
  final Money limitAmount;
  final int version;

  static const fallback = BusinessProfile(
    trade: 'OTHER',
    language: 'fr',
    limitEnabled: false,
    limitAmount: Money.zero,
    version: 0,
  );

  factory BusinessProfile.fromJson(Map<String, dynamic> j) => BusinessProfile(
    trade: j['trade'] as String,
    language: j['language'] as String,
    limitEnabled: j['limitEnabled'] as bool,
    limitAmount: Money.fromJson(j['limitAmount'] as String),
    version: (j['version'] as num).toInt(),
  );

  /// Alert from 90 % (exact integer comparison), blocked once the limit is reached.
  CustomerStatus statusFor(Money balance) {
    if (balance.millimes == 0) return CustomerStatus.paid;
    if (!limitEnabled) return CustomerStatus.owes;
    if (balance >= limitAmount) return CustomerStatus.blocked;
    if (balance.millimes * 10 >= limitAmount.millimes * 9) {
      return CustomerStatus.nearLimit;
    }
    return CustomerStatus.owes;
  }
}

enum CreditCheck { ok, near, reachesLimit, blocked }

/// Same rule as the server (ADR 0001): equality allowed, beyond refused, alert from 90 %.
class LimitCheck {
  const LimitCheck(this.result, this.maxAllowed);

  final CreditCheck result;

  /// Largest credit still allowed (null when the limit is disabled).
  final Money? maxAllowed;

  factory LimitCheck.of(BusinessProfile p, Money balance, Money amount) {
    if (!p.limitEnabled) return const LimitCheck(CreditCheck.ok, null);
    final limit = p.limitAmount.millimes;
    final max = Money.ofMillimes(
      balance.millimes >= limit ? 0 : limit - balance.millimes,
    );
    final after = balance.millimes + amount.millimes;
    if (after > limit || (amount.millimes == 0 && balance.millimes >= limit)) {
      return LimitCheck(CreditCheck.blocked, max);
    }
    if (after == limit) return LimitCheck(CreditCheck.reachesLimit, max);
    if (after * 10 >= limit * 9) return LimitCheck(CreditCheck.near, max);
    return LimitCheck(CreditCheck.ok, max);
  }
}

abstract class BusinessRepository {
  Future<BusinessProfile> load();
  Future<BusinessProfile> update(
    BusinessProfile current, {
    bool? limitEnabled,
    Money? limitAmount,
    String? language,
    String? trade,
  });
}

class HttpBusinessRepository implements BusinessRepository {
  HttpBusinessRepository(this.dio);
  final Dio dio;

  @override
  Future<BusinessProfile> load() async {
    try {
      final r = await dio.get('/business/settings');
      return BusinessProfile.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<BusinessProfile> update(
    BusinessProfile current, {
    bool? limitEnabled,
    Money? limitAmount,
    String? language,
    String? trade,
  }) async {
    try {
      final r = await dio.patch(
        '/business/settings',
        data: {
          'version': current.version,
          'limitEnabled': ?limitEnabled,
          'limitAmount': ?limitAmount?.toJson(),
          'language': ?language,
          'trade': ?trade,
        },
      );
      return BusinessProfile.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final remoteBusinessRepositoryProvider = Provider<BusinessRepository>(
  (ref) => HttpBusinessRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

/// Cached for offline reading (P13); changes always need the network.
final businessRepositoryProvider = Provider<BusinessRepository>((ref) {
  final remote = ref.watch(remoteBusinessRepositoryProvider);
  final store = ref.watch(offlineStoreProvider);
  return store == null
      ? remote
      : LocalFirstBusinessRepository(
          remote,
          store,
          ref.read(connectivityProvider.notifier),
        );
});

/// Reloaded whenever the signed-in user changes.
final businessProfileProvider =
    AsyncNotifierProvider<BusinessProfileNotifier, BusinessProfile>(
      BusinessProfileNotifier.new,
    );

class BusinessProfileNotifier extends AsyncNotifier<BusinessProfile> {
  @override
  Future<BusinessProfile> build() async {
    final auth = ref.watch(authProvider);
    if (auth is! SignedIn) return BusinessProfile.fallback;
    return ref.read(businessRepositoryProvider).load();
  }

  Future<BusinessProfile> save({
    bool? limitEnabled,
    Money? limitAmount,
    String? language,
    String? trade,
  }) async {
    final current = state.value ?? await future;
    final next = await ref
        .read(businessRepositoryProvider)
        .update(
          current,
          limitEnabled: limitEnabled,
          limitAmount: limitAmount,
          language: language,
          trade: trade,
        );
    state = AsyncData(next);
    return next;
  }
}
