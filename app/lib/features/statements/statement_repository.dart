import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/models.dart';
import '../../core/money/money.dart';
import '../../core/network/api_error.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';

EntryType _type(String t) => switch (t) {
  'CREDIT' => EntryType.credit,
  'PAYMENT' => EntryType.payment,
  _ => EntryType.reversal,
};

class StatementLine {
  const StatementLine({
    required this.id,
    required this.type,
    required this.amount,
    required this.balance,
    required this.occurredAt,
    this.note,
    this.reason,
    this.reversedBy,
  });

  final String id;
  final EntryType type;
  final Money amount;

  /// Customer balance right after this line (server order).
  final Money balance;
  final DateTime occurredAt;
  final String? note;
  final String? reason;
  final String? reversedBy;

  factory StatementLine.fromJson(Map<String, dynamic> j) => StatementLine(
    id: j['id'] as String,
    type: _type(j['type'] as String),
    amount: Money.fromJson(j['amount'] as String),
    balance: Money.fromJson(j['balance'] as String),
    occurredAt: DateTime.parse(j['occurredAt'] as String),
    note: j['note'] as String?,
    reason: j['reason'] as String?,
    reversedBy: j['reversedBy'] as String?,
  );
}

class Statement {
  const Statement({
    required this.customerId,
    required this.customerName,
    required this.merchantName,
    required this.openingBalance,
    required this.credits,
    required this.payments,
    required this.corrections,
    required this.closingBalance,
    required this.lines,
    required this.generatedAt,
    this.from,
    this.to,
    this.truncated = false,
    this.provisional = false,
  });

  final String customerId;
  final String customerName;
  final String merchantName;
  final DateTime? from;
  final DateTime? to;
  final Money openingBalance;
  final Money credits;
  final Money payments;
  final Money corrections;
  final Money closingBalance;
  final List<StatementLine> lines;
  final bool truncated;
  final DateTime generatedAt;

  /// Shown from the last copy while the server cannot be reached ("non synchronisé").
  final bool provisional;

  Statement asProvisional() => Statement(
    customerId: customerId,
    customerName: customerName,
    merchantName: merchantName,
    from: from,
    to: to,
    openingBalance: openingBalance,
    credits: credits,
    payments: payments,
    corrections: corrections,
    closingBalance: closingBalance,
    lines: lines,
    truncated: truncated,
    generatedAt: generatedAt,
    provisional: true,
  );

  factory Statement.fromJson(Map<String, dynamic> j) {
    final t = j['totals'] as Map<String, dynamic>;
    DateTime? date(Object? v) => v == null ? null : DateTime.parse(v as String);
    return Statement(
      customerId: j['customerId'] as String,
      customerName: j['customerName'] as String,
      merchantName: j['merchantName'] as String,
      from: date(j['from']),
      to: date(j['to']),
      openingBalance: Money.fromJson(j['openingBalance'] as String),
      credits: Money.fromJson(t['credits'] as String),
      payments: Money.fromJson(t['payments'] as String),
      corrections: Money.fromJson(t['corrections'] as String),
      closingBalance: Money.fromJson(j['closingBalance'] as String),
      lines: [
        for (final l in j['lines'] as List)
          StatementLine.fromJson(l as Map<String, dynamic>),
      ],
      truncated: j['truncated'] as bool? ?? false,
      generatedAt: DateTime.parse(j['generatedAt'] as String),
    );
  }
}

class Receipt {
  const Receipt({
    required this.merchantName,
    required this.customerName,
    required this.entry,
    required this.customerBalance,
    required this.generatedAt,
  });

  final String merchantName;
  final String customerName;
  final StatementLine entry;
  final Money customerBalance;
  final DateTime generatedAt;

  factory Receipt.fromJson(Map<String, dynamic> j) => Receipt(
    merchantName: j['merchantName'] as String,
    customerName: j['customerName'] as String,
    entry: StatementLine.fromJson(j['entry'] as Map<String, dynamic>),
    customerBalance: Money.fromJson(j['customerBalance'] as String),
    generatedAt: DateTime.parse(j['generatedAt'] as String),
  );
}

enum StatementPeriod { all, thisMonth, last30Days }

typedef StatementQuery = ({String customerId, StatementPeriod period});

abstract class StatementRepository {
  Future<Statement> statement(
    String customerId, {
    DateTime? from,
    DateTime? to,
  });
  Future<Receipt> receipt(String entryId);
}

class HttpStatementRepository implements StatementRepository {
  HttpStatementRepository(this.dio);
  final Dio dio;

  @override
  Future<Statement> statement(
    String customerId, {
    DateTime? from,
    DateTime? to,
  }) async {
    try {
      final r = await dio.get(
        '/customers/$customerId/statement',
        queryParameters: {
          'from': ?from?.toUtc().toIso8601String(),
          'to': ?to?.toUtc().toIso8601String(),
        },
      );
      return Statement.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<Receipt> receipt(String entryId) async {
    try {
      final r = await dio.get('/ledger/$entryId/receipt');
      return Receipt.fromJson(r.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final statementRepositoryProvider = Provider<StatementRepository>(
  (ref) => HttpStatementRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

final statementClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Last statement fetched per customer and period, kept in memory for this session only.
/// shortcut: memory cache, replaced by the Drift store in P13 (survives restarts there).
final _statementCache = <StatementQuery, Statement>{};

final statementProvider = FutureProvider.autoDispose
    .family<Statement, StatementQuery>((ref, q) async {
      final now = ref.read(statementClockProvider)();
      final (from, to) = switch (q.period) {
        StatementPeriod.all => (null, null),
        StatementPeriod.thisMonth => (DateTime(now.year, now.month), now),
        StatementPeriod.last30Days => (
          now.subtract(const Duration(days: 30)),
          now,
        ),
      };
      try {
        final s = await ref
            .read(statementRepositoryProvider)
            .statement(q.customerId, from: from, to: to);
        _statementCache[q] = s;
        return s;
      } on ApiError catch (e) {
        final cached = _statementCache[q];
        if (e.code == ApiError.network && cached != null) {
          return cached.asProvisional();
        }
        rethrow;
      }
    });

/// Signing out must not leave another person's figures in memory.
void clearStatementCache() => _statementCache.clear();
