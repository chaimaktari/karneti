import 'package:dio/dio.dart';

import '../../../core/sync/offline.dart';
import '../../business/business_profile.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/models.dart';
import '../../../core/money/money.dart';
import '../../../core/network/api_error.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';

class LedgerResult {
  const LedgerResult({
    required this.entry,
    required this.balance,
    required this.alert,
    required this.reached,
  });

  final LedgerEntry entry;
  final Money balance;
  final bool alert;
  final bool reached;

  factory LedgerResult.fromJson(Map<String, dynamic> j, String customerId) {
    final e = Map<String, dynamic>.from(j['entry'] as Map)
      ..['customerId'] = customerId;
    final limit = j['limit'] as Map<String, dynamic>;
    return LedgerResult(
      entry: LedgerEntry.fromJson(e),
      balance: Money.fromJson(j['balance'] as String),
      alert: limit['alert'] as bool,
      reached: limit['reached'] as bool,
    );
  }
}

class EntriesPage {
  const EntriesPage(this.items, this.nextCursor);
  final List<LedgerEntry> items;
  final String? nextCursor;
}

abstract class LedgerRepository {
  /// [operationId] is generated once per user action and reused on retry (idempotent).
  Future<LedgerResult> credit(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    String? voiceId,
    DateTime? occurredAt,
  });

  /// [occurredAt] defaults to now; an offline operation replays its own time.
  Future<LedgerResult> payment(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    DateTime? occurredAt,
  });

  /// Cancels a credit with one inverse entry (V1: credits only).
  Future<LedgerResult> reverse(
    LedgerEntry credit,
    String operationId,
    String reason,
  );

  /// Newest first.
  Future<EntriesPage> history(String customerId, {String? cursor});

  Future<LedgerEntry> entry(String entryId);
}

class HttpLedgerRepository implements LedgerRepository {
  HttpLedgerRepository(this.dio);
  final Dio dio;

  @override
  Future<LedgerResult> credit(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    String? voiceId,
    DateTime? occurredAt,
  }) => _post(
    'credits',
    customerId,
    operationId,
    amount,
    note,
    voiceId,
    occurredAt,
  );

  @override
  Future<LedgerResult> payment(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    DateTime? occurredAt,
  }) => _post(
    'payments',
    customerId,
    operationId,
    amount,
    note,
    null,
    occurredAt,
  );

  @override
  Future<LedgerResult> reverse(
    LedgerEntry credit,
    String operationId,
    String reason,
  ) => _call(() async {
    final r = await dio.post(
      '/entries/${credit.id}/reversal',
      data: {
        'operationId': operationId,
        'reason': reason,
        'occurredAt': _now(),
      },
    );
    return LedgerResult.fromJson(
      r.data as Map<String, dynamic>,
      credit.customerId,
    );
  });

  @override
  Future<EntriesPage> history(String customerId, {String? cursor}) =>
      _call(() async {
        final r = await dio.get(
          '/customers/$customerId/entries',
          queryParameters: {'cursor': ?cursor},
        );
        final j = r.data as Map<String, dynamic>;
        return EntriesPage([
          for (final e in j['items'] as List)
            LedgerEntry.fromJson(e as Map<String, dynamic>),
        ], j['nextCursor'] as String?);
      });

  @override
  Future<LedgerEntry> entry(String entryId) => _call(() async {
    final r = await dio.get('/entries/$entryId');
    return LedgerEntry.fromJson(r.data as Map<String, dynamic>);
  });

  Future<LedgerResult> _post(
    String kind,
    String customerId,
    String operationId,
    Money amount,
    String? note, [
    String? voiceId,
    DateTime? occurredAt,
  ]) => _call(() async {
    final r = await dio.post(
      '/customers/$customerId/$kind',
      data: {
        'operationId': operationId,
        'amount': amount.toJson(),
        'note': ?note,
        'voiceId': ?voiceId,
        'occurredAt': (occurredAt ?? DateTime.now()).toUtc().toIso8601String(),
      },
    );
    return LedgerResult.fromJson(r.data as Map<String, dynamic>, customerId);
  });

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final remoteLedgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => HttpLedgerRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

/// Credits and payments are written on the device first (P13); plain HTTP on the Web.
final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final remote = ref.watch(remoteLedgerRepositoryProvider);
  final store = ref.watch(offlineStoreProvider);
  return store == null
      ? remote
      : LocalFirstLedgerRepository(
          remote,
          store,
          ref.read(connectivityProvider.notifier),
          () => ref.read(businessProfileProvider.future),
          kick: () => ref.read(outboxSyncProvider.notifier).flush(),
        );
});

/// One customer's history, newest first; [HistoryNotifier.loadMore] appends older pages.
final historyProvider =
    AsyncNotifierProvider.family<HistoryNotifier, EntriesPage, String>(
      HistoryNotifier.new,
    );

class HistoryNotifier extends AsyncNotifier<EntriesPage> {
  HistoryNotifier(this.customerId);
  final String customerId;

  @override
  Future<EntriesPage> build() =>
      ref.read(ledgerRepositoryProvider).history(customerId);

  Future<void> loadMore() async {
    final current = state.value;
    if (current?.nextCursor == null || state.isLoading) return;
    final next = await ref
        .read(ledgerRepositoryProvider)
        .history(customerId, cursor: current!.nextCursor);
    state = AsyncData(
      EntriesPage([...current.items, ...next.items], next.nextCursor),
    );
  }
}

final entryProvider = FutureProvider.autoDispose.family<LedgerEntry, String>(
  (ref, id) => ref.read(ledgerRepositoryProvider).entry(id),
);
