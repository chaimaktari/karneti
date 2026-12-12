import '../money/money.dart';

enum SyncStatus { pending, confirmed, rejected }

enum EntryType { credit, payment, reversal }

/// Wire DTO <-> domain. Amounts are JSON strings ("20.000"), ids UUID strings,
/// dates ISO-8601 UTC.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.phone,
    this.note,
    this.balance = Money.zero,
    this.version = 0,
    this.archived = false,
    this.confirmedBalance,
    this.localOnly = false,
  });

  final String id;
  final String name;

  /// Server-confirmed balance when it differs from [balance] (operations waiting to sync).
  final Money? confirmedBalance;

  /// Created offline on this device, not yet accepted by the server.
  final bool localOnly;

  bool get hasPending => localOnly || confirmedBalance != null;
  final bool archived;
  final String? phone;
  final String? note;
  final Money balance;
  final int version;

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
    note: j['note'] as String?,
    balance: Money.fromJson(j['balance'] as String? ?? '0.000'),
    version: (j['version'] as num?)?.toInt() ?? 0,
    archived: j['archived'] as bool? ?? false,
  );
}

class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.customerId,
    required this.type,
    required this.amount,
    required this.occurredAt,
    this.note,
    this.originalEntryId,
    this.reason,
    this.status = SyncStatus.confirmed,
    this.balanceAfter,
    this.recordedAt,
    this.reversedBy,
    this.voiceId,
  });

  final String id;
  final String customerId;
  final EntryType type;
  final Money amount;
  final DateTime occurredAt;
  final String? note;
  final String? originalEntryId;
  final String? reason;
  final SyncStatus status;

  /// Server-side running balance and clock; null while only local.
  final Money? balanceAfter;
  final DateTime? recordedAt;

  /// Id of the correction that cancelled this credit, if any.
  final String? reversedBy;

  /// Voice note documenting this credit, if any (audio may have expired).
  final String? voiceId;

  /// Signed effect on the balance, in millimes.
  int get deltaMillimes =>
      type == EntryType.credit ? amount.millimes : -amount.millimes;

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
    id: j['id'] as String,
    customerId: j['customerId'] as String,
    type: EntryType.values.byName((j['type'] as String).toLowerCase()),
    amount: Money.fromJson(j['amount'] as String),
    occurredAt: DateTime.parse(j['occurredAt'] as String),
    note: j['note'] as String?,
    originalEntryId: j['originalEntryId'] as String?,
    reason: j['reason'] as String?,
    balanceAfter: j['balanceAfter'] == null
        ? null
        : Money.fromJson(j['balanceAfter'] as String),
    recordedAt: j['recordedAt'] == null
        ? null
        : DateTime.parse(j['recordedAt'] as String),
    reversedBy: j['reversedBy'] as String?,
    voiceId: j['voiceId'] as String?,
  );
}
