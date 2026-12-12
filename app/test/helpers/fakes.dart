import 'dart:typed_data';

import 'package:karneti/core/network/api_error.dart' show ApiError;
import 'package:karneti/features/home/home_screen.dart';
import 'package:karneti/features/voice/data/extraction_repository.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:karneti/features/statements/statement_repository.dart';
import 'package:karneti/features/statements/statement_screen.dart';
import 'package:karneti/features/voice/data/voice_repository.dart';
import 'package:karneti/features/credits/data/ledger_repository.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/features/business/business_profile.dart';
import 'package:karneti/features/customers/data/customers_repository.dart';

import 'package:karneti/features/auth/data/auth_repository.dart';

const testMe = Me(
  userId: 'u1',
  displayName: 'Nassim',
  businessId: 'b1',
  onboarded: true,
  trade: 'GROCERY',
  language: 'fr',
);

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.restored, this.failWith, this.me_ = testMe});

  Me? restored;
  ApiError? failWith;
  Me me_;
  final calls = <String>[];

  Future<Me> _result(String call) async {
    calls.add(call);
    if (failWith != null) throw failWith!;
    return me_;
  }

  @override
  Future<Me?> restore() async => restored;
  @override
  Future<Me> login(String login, String password) => _result('login:$login');
  @override
  Future<Me> register(String name, String login, String password) =>
      _result('register:$login');
  @override
  Future<void> forgot(String login) async => calls.add('forgot:$login');
  @override
  Future<void> reset(String login, String code, String newPassword) async {
    calls.add('reset:$login:$code');
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> logout({bool force = false}) async {
    calls.add(force ? 'logout:force' : 'logout');
    if (!force && failWith != null) throw failWith!;
  }

  @override
  Future<Me> me() => _result('me');

  @override
  Future<Me> changePassword(String current, String next) =>
      _result('change:$current:$next');
}

class FakeBusinessRepository implements BusinessRepository {
  FakeBusinessRepository([BusinessProfile? profile])
    : profile =
          profile ??
          BusinessProfile(
            trade: 'GROCERY',
            language: 'fr',
            limitEnabled: true,
            limitAmount: limit100,
            version: 1,
          );
  BusinessProfile profile;
  @override
  Future<BusinessProfile> load() async => profile;

  final updates = <String>[];

  @override
  Future<BusinessProfile> update(
    BusinessProfile current, {
    bool? limitEnabled,
    Money? limitAmount,
    String? language,
    String? trade,
  }) async {
    updates.add(
      '$limitEnabled:${limitAmount?.toJson()}:$language${trade == null ? '' : ':$trade'}',
    );
    return profile = BusinessProfile(
      trade: trade ?? current.trade,
      language: language ?? current.language,
      limitEnabled: limitEnabled ?? current.limitEnabled,
      limitAmount: limitAmount ?? current.limitAmount,
      version: current.version + 1,
    );
  }
}

class FakeCustomersRepository implements CustomersRepository {
  FakeCustomersRepository([List<Customer>? seed]) : items = [...?seed];
  final List<Customer> items;
  final created = <String>[];
  ApiError? failWith;

  @override
  Future<List<Customer>> list() async =>
      items.where((c) => !c.archived).toList();
  @override
  Future<Customer> get(String id) async => items.firstWhere((c) => c.id == id);
  @override
  Future<Customer> create({
    required String id,
    required String name,
    String? phone,
    String? note,
  }) async {
    if (failWith != null) throw failWith!;
    created.add(id);
    final c = Customer(id: id, name: name, phone: phone, note: note);
    items.add(c);
    return c;
  }

  @override
  Future<Customer> update(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  }) async {
    if (failWith != null) throw failWith!;
    final u = Customer(
      id: c.id,
      name: name ?? c.name,
      phone: phone ?? c.phone,
      note: note ?? c.note,
      balance: c.balance,
      version: c.version + 1,
      archived: archived ?? c.archived,
    );
    items[items.indexWhere((x) => x.id == c.id)] = u;
    return u;
  }
}

Customer cust(String id, String name, String balance) =>
    Customer(id: id, name: name, balance: Money.parse(balance));

// Money.parse is not const; keep a single shared instance for the default profile.
final limit100 = Money.parse('100');

class FakeLedgerRepository implements LedgerRepository {
  final ops = <String>[];
  ApiError? failWith;
  Money Function(String customerId)? balanceOf;

  /// Oldest first; history pages read it newest first.
  final entries = <LedgerEntry>[];
  int pageSize = 50;

  LedgerResult _add(
    String customerId,
    EntryType type,
    Money amount, {
    String? note,
    String? reason,
    String? originalEntryId,
  }) {
    final before = balanceOf?.call(customerId) ?? Money.zero;
    final balance = type == EntryType.credit
        ? before + amount
        : before - amount;
    final e = LedgerEntry(
      id: 'e${ops.length}',
      customerId: customerId,
      type: type,
      amount: amount,
      occurredAt: DateTime.utc(2026, 12, 11),
      recordedAt: DateTime.utc(2026, 12, 11, 9, 41),
      note: note,
      reason: reason,
      originalEntryId: originalEntryId,
      balanceAfter: balance,
    );
    entries.add(e);
    return LedgerResult(
      entry: e,
      balance: balance,
      alert: balance.millimes * 10 >= 90000 * 1,
      reached: balance.millimes >= 100000,
    );
  }

  @override
  Future<LedgerResult> credit(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    String? voiceId,
    DateTime? occurredAt,
  }) async {
    ops.add(
      '$customerId:$operationId:${amount.toJson()}:$note${voiceId == null ? '' : ':$voiceId'}',
    );
    if (failWith != null) throw failWith!;
    return _add(customerId, EntryType.credit, amount, note: note);
  }

  @override
  Future<LedgerResult> payment(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    DateTime? occurredAt,
  }) async {
    ops.add('pay:$customerId:$operationId:${amount.toJson()}');
    if (failWith != null) throw failWith!;
    return _add(customerId, EntryType.payment, amount, note: note);
  }

  @override
  Future<LedgerResult> reverse(
    LedgerEntry credit,
    String operationId,
    String reason,
  ) async {
    ops.add('reverse:${credit.id}:$reason');
    if (failWith != null) throw failWith!;
    final r = _add(
      credit.customerId,
      EntryType.reversal,
      credit.amount,
      reason: reason,
      originalEntryId: credit.id,
    );
    final i = entries.indexWhere((e) => e.id == credit.id);
    if (i >= 0) {
      final o = entries[i];
      entries[i] = LedgerEntry(
        id: o.id,
        customerId: o.customerId,
        type: o.type,
        amount: o.amount,
        occurredAt: o.occurredAt,
        recordedAt: o.recordedAt,
        note: o.note,
        balanceAfter: o.balanceAfter,
        reversedBy: r.entry.id,
      );
    }
    return r;
  }

  @override
  Future<EntriesPage> history(String customerId, {String? cursor}) async {
    final all = entries.reversed
        .where((e) => e.customerId == customerId)
        .toList();
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, all.length);
    return EntriesPage(
      all.sublist(start, end),
      end < all.length ? '$end' : null,
    );
  }

  @override
  Future<LedgerEntry> entry(String entryId) async =>
      entries.firstWhere((e) => e.id == entryId);
}

class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository(this.customers);
  final FakeCustomersRepository customers;
  int loads = 0;

  @override
  Future<Dashboard> load() async {
    loads++;
    final owing = customers.items.where((c) => c.balance.millimes > 0);
    return Dashboard(
      totalOwed: owing.fold(Money.zero, (s, c) => s + c.balance),
      debtors: owing.length,
      recent: customers.items.take(5).toList(),
    );
  }
}

class FakeRecorder implements VoiceRecorder {
  Object? startError;
  bool recording = false;
  int cancels = 0;

  @override
  Future<void> start() async {
    if (startError != null) throw startError!;
    recording = true;
  }

  @override
  Future<Uint8List> stop() async {
    recording = false;
    return wavFromPcm16(Uint8List(3200), 16000);
  }

  @override
  Future<void> cancel() async {
    recording = false;
    cancels++;
  }
}

class FakeVoiceRepository implements VoiceRepository {
  final uploads = <String>[];
  final reviews = <String>[];
  final retries = <String>[];
  final List<ApiError> uploadErrors = [];

  /// States returned by successive get() calls; the last one repeats.
  List<VoiceNote> polls = [
    const VoiceNote(
      id: 'v1',
      state: 'TRANSCRIBED',
      version: 1,
      transcript: 'zouz kilo tmatem, thletha khobz',
    ),
  ];
  List<VoiceNote> afterRetry = [];

  @override
  Future<VoiceNote> upload(
    String clientVoiceId,
    Uint8List wav,
    Duration duration, {
    required bool consent,
  }) async {
    uploads.add('$clientVoiceId:${duration.inSeconds}:$consent:${wav.length}');
    if (uploadErrors.isNotEmpty) throw uploadErrors.removeAt(0);
    return const VoiceNote(id: 'v1', state: 'UPLOADED', version: 0);
  }

  @override
  Future<VoiceNote> get(String id) async =>
      polls.length > 1 ? polls.removeAt(0) : polls.first;

  @override
  Future<VoiceNote> retry(String id) async {
    retries.add(id);
    polls = afterRetry;
    return const VoiceNote(id: 'v1', state: 'UPLOADED', version: 0);
  }

  @override
  Future<void> review(
    VoiceNote note,
    String editedNote,
    List<DetectedItem> items,
  ) async => reviews.add('${note.id}:$editedNote:${items.length}');

  @override
  Future<Uint8List> audio(String id) async =>
      wavFromPcm16(Uint8List(10), 16000);
}

class FakePlayer implements VoicePlayer {
  final played = <int>[];

  @override
  Future<void> play(Uint8List wav) async => played.add(wav.length);

  @override
  Future<void> stop() async {}
}

class FakeExtractionRepository implements ExtractionRepository {
  @override
  Future<List<DetectedItem>> extract(String text) async => [
    const DetectedItem(
      source: 'zouz kilo tmatem',
      productId: 'tomato',
      nameFr: 'Tomates',
      quantity: '2',
      unit: 'kg',
      needsReview: false,
    ),
  ];
}

class FakeBiometrics implements Biometrics {
  bool isAvailable = false;
  bool accept = true;
  int prompts = 0;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return accept;
  }
}

Statement ahmedStatement({bool corrections = false}) => Statement(
  customerId: 'a',
  customerName: 'Ahmed',
  merchantName: 'Nassim',
  openingBalance: Money.zero,
  credits: Money.parse('115'),
  payments: Money.parse('20'),
  corrections: corrections ? Money.parse('40') : Money.zero,
  closingBalance: Money.parse(corrections ? '55' : '95'),
  generatedAt: DateTime.utc(2026, 12, 12, 9),
  lines: [
    StatementLine(
      id: 'e1',
      type: EntryType.credit,
      amount: Money.parse('75'),
      balance: Money.parse('75'),
      occurredAt: DateTime.utc(2026, 12, 1),
      note: '2 kg tomates',
    ),
    StatementLine(
      id: 'e2',
      type: EntryType.credit,
      amount: Money.parse('40'),
      balance: Money.parse('115'),
      occurredAt: DateTime.utc(2026, 12, 5),
    ),
    StatementLine(
      id: 'e3',
      type: EntryType.payment,
      amount: Money.parse('20'),
      balance: Money.parse('95'),
      occurredAt: DateTime.utc(2026, 12, 8),
    ),
  ],
);

class FakeStatementRepository implements StatementRepository {
  final calls = <String>[];
  ApiError? failWith;
  Statement next = ahmedStatement();

  @override
  Future<Statement> statement(
    String customerId, {
    DateTime? from,
    DateTime? to,
  }) async {
    calls.add(
      '$customerId:${from?.toIso8601String()}:${to?.toIso8601String()}',
    );
    if (failWith != null) throw failWith!;
    return next;
  }

  @override
  Future<Receipt> receipt(String entryId) async {
    calls.add('receipt:$entryId');
    return Receipt(
      merchantName: 'Nassim',
      customerName: 'Ahmed',
      entry: next.lines.firstWhere((l) => l.id == entryId),
      customerBalance: next.closingBalance,
      generatedAt: DateTime.utc(2026, 12, 12, 9),
    );
  }
}

class FakePdfShare implements PdfShare {
  final shared = <String>[];
  final saved = <String>[];
  final bytes = <Uint8List>[];
  bool accept = true;

  @override
  Future<bool> share(Uint8List pdf, String filename) async {
    shared.add(filename);
    bytes.add(pdf);
    return accept;
  }

  @override
  Future<bool> save(Uint8List pdf, String filename) async {
    saved.add(filename);
    bytes.add(pdf);
    return accept;
  }
}
