import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/data/auth_repository.dart';
import '../domain/models.dart';
import '../money/money.dart';
import '../network/api_error.dart';
import '../storage/local_db.dart';

enum PushOutcome { applied, rejected, retry }

class PushResult {
  const PushResult(
    this.opId,
    this.outcome, {
    this.code,
    this.entry,
    this.balance,
    this.customer,
  });

  factory PushResult.fromJson(Map<String, dynamic> j) => PushResult(
    j['opId'] as String,
    PushOutcome.values.byName((j['status'] as String).toLowerCase()),
    code: j['code'] as String?,
    entry: j['entry'] == null
        ? null
        : LedgerEntry.fromJson(j['entry'] as Map<String, dynamic>),
    balance: j['balance'] == null ? null : Money.parse(j['balance'] as String),
    customer: j['customer'] == null
        ? null
        : Customer.fromJson(j['customer'] as Map<String, dynamic>),
  );

  final String opId;
  final PushOutcome outcome;
  final String? code;
  final LedgerEntry? entry;
  final Money? balance;
  final Customer? customer;
}

/// What changed on the server (other devices included) since a cursor.
class SyncChanges {
  const SyncChanges({
    this.customers = const [],
    this.entries = const [],
    this.settings,
    required this.cursor,
    this.hasMore = false,
    this.snapshot = false,
  });

  final List<Customer> customers;
  final List<LedgerEntry> entries;

  /// Business profile JSON when it changed.
  final Map<String, dynamic>? settings;
  final String cursor;
  final bool hasMore;

  /// Bootstrap: [customers] is the full list.
  final bool snapshot;
}

abstract class SyncApi {
  Future<SyncChanges> bootstrap();
  Future<SyncChanges> pull(String cursor);

  /// One result per operation, in order.
  Future<List<PushResult>> push(List<OutboxData> ops);
}

class HttpSyncApi implements SyncApi {
  HttpSyncApi(this.dio);
  final Dio dio;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  static Map<String, dynamic> _op(OutboxData o) => {
    'opId': o.opId,
    'kind': o.kind.toUpperCase(),
    'customerId': o.customerId,
    'amount': o.amount == null ? null : Money.ofMillimes(o.amount!).toJson(),
    'note': o.note,
    'voiceId': o.kind == 'voice' ? null : o.voiceId,
    'name': o.name,
    'phone': o.phone,
    'occurredAt': o.occurredAt.toUtc().toIso8601String(),
    'clientVoiceId': o.kind == 'voice' ? o.voiceId : null,
    'entryOperationId': o.entryOpId,
  };

  @override
  Future<SyncChanges> bootstrap() => _call(() async {
    final j = (await dio.post('/sync/bootstrap')).data as Map<String, dynamic>;
    return SyncChanges(
      customers: [
        for (final c in j['customers'] as List)
          Customer.fromJson(c as Map<String, dynamic>),
      ],
      settings: j['settings'] as Map<String, dynamic>?,
      cursor: j['cursor'] as String,
      snapshot: true,
    );
  });

  @override
  Future<SyncChanges> pull(String cursor) => _call(() async {
    final j =
        (await dio.get(
              '/sync/pull',
              queryParameters: {'cursor': cursor, 'limit': 200},
            )).data
            as Map<String, dynamic>;
    final customers = <Customer>[];
    final entries = <LedgerEntry>[];
    Map<String, dynamic>? settings;
    for (final raw in j['items'] as List) {
      final c = raw as Map<String, dynamic>;
      switch (c['entity']) {
        case 'CUSTOMER':
          customers.add(
            Customer.fromJson(c['customer'] as Map<String, dynamic>),
          );
        case 'LEDGER':
          entries.add(LedgerEntry.fromJson(c['entry'] as Map<String, dynamic>));
        case 'SETTINGS':
          settings = c['settings'] as Map<String, dynamic>;
      }
    }
    return SyncChanges(
      customers: customers,
      entries: entries,
      settings: settings,
      cursor: j['cursor'] as String,
      hasMore: j['hasMore'] as bool,
    );
  });

  @override
  Future<List<PushResult>> push(List<OutboxData> ops) => _call(() async {
    final j =
        (await dio.post(
              '/sync/push',
              data: {'operations': ops.map(_op).toList()},
            )).data
            as Map<String, dynamic>;
    return [
      for (final r in j['results'] as List)
        PushResult.fromJson(r as Map<String, dynamic>),
    ];
  });
}

final syncApiProvider = Provider<SyncApi>(
  (ref) =>
      HttpSyncApi((ref.read(authRepositoryProvider) as HttpAuthRepository).dio),
);
