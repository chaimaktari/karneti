import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/business/business_profile.dart';
import '../../features/credits/data/ledger_repository.dart';
import '../../features/customers/data/customers_repository.dart';
import '../../features/home/home_screen.dart';
import '../../features/voice/data/voice_repository.dart';
import '../domain/models.dart';
import '../money/money.dart';
import '../network/api_error.dart';
import '../storage/local_db.dart';
import 'sync_api.dart';
import '../ui/components.dart' show CustomerStatus;

bool _offline(Object e) => e is ApiError && e.code == ApiError.network;

/// Errors that say nothing about the operation itself: keep it pending and retry later.
bool _retryLater(Object e) =>
    _offline(e) ||
    (e is ApiError &&
        (e.code == 'SESSION_EXPIRED' ||
            e.status == 401 ||
            e.status == 429 ||
            (e.status ?? 0) >= 500));

EntryType _type(String t) => EntryType.values.byName(t.toLowerCase());

/// Device store for the signed-in business; null on the Web (online only in V1).
final offlineStoreProvider = Provider<OfflineStore?>((ref) {
  final db = ref.watch(localDbProvider);
  if (db == null) return null;
  return OfflineStore(
    db,
    () => switch (ref.read(authProvider)) {
      SignedIn(:final me) => me.businessId,
      _ => '',
    },
    onChange: () => ref.read(outboxSyncProvider.notifier).refresh(),
  );
});

final outboxSyncProvider = NotifierProvider<OutboxSync, SyncState>(
  OutboxSync.new,
);

/// Voice result id meaning "recorded, still on this device" (UI 41): linked after the credit.
const pendingVoicePrefix = 'pending:';

/// Last known online/offline state, driven by the outcome of real requests (no polling).
final connectivityProvider = NotifierProvider<Connectivity, bool>(
  Connectivity.new,
);

class Connectivity extends Notifier<bool> {
  @override
  bool build() => true;

  void report(Object? error) {
    final online = error == null || !_offline(error);
    if (online != state) state = online;
  }
}

/// Local copy + outbox for one business. Writes to the outbox are transactional with the
/// local projection: an operation is either fully recorded on the device or not at all.
class OfflineStore {
  OfflineStore(this.db, this.businessId, {this.onChange});

  final LocalDb db;
  final String Function() businessId;
  final void Function()? onChange;

  String get _b => businessId();

  Future<List<OutboxData>> pending({String? customerId}) =>
      (db.select(db.outbox)
            ..where(
              (o) =>
                  o.businessId.equals(_b) &
                  (customerId == null
                      ? const Constant(true)
                      : o.customerId.equals(customerId)),
            )
            ..orderBy([(o) => OrderingTerm.asc(o.seq)]))
          .get();

  int _delta(OutboxData o) => o.state != 'pending' || o.amount == null
      ? 0
      : o.kind == 'credit'
      ? o.amount!
      : -o.amount!;

  Customer _customer(LocalCustomer c, List<OutboxData> ops) {
    final delta = ops
        .where((o) => o.customerId == c.id)
        .fold<int>(0, (s, o) => s + _delta(o));
    return Customer(
      id: c.id,
      name: c.name,
      phone: c.phone,
      note: c.note,
      version: c.version,
      archived: c.archived,
      localOnly: c.localOnly,
      balance: Money.ofMillimes(c.balance + delta),
      confirmedBalance: delta == 0 ? null : Money.ofMillimes(c.balance),
    );
  }

  /// Customers with the local projection (confirmed balance + pending operations).
  Future<List<Customer>> customers() async {
    final rows = await (db.select(
      db.localCustomers,
    )..where((c) => c.businessId.equals(_b) & c.archived.equals(false))).get();
    final ops = await pending();
    return [for (final c in rows) _customer(c, ops)];
  }

  Future<Customer?> customer(String id) async {
    final row =
        await (db.select(db.localCustomers)
              ..where((c) => c.businessId.equals(_b) & c.id.equals(id)))
            .getSingleOrNull();
    return row == null ? null : _customer(row, await pending(customerId: id));
  }

  LocalCustomersCompanion _row(Customer c, {bool localOnly = false}) =>
      LocalCustomersCompanion.insert(
        businessId: _b,
        id: c.id,
        name: c.name,
        phone: Value(c.phone),
        note: Value(c.note),
        balance: (c.confirmedBalance ?? c.balance).millimes,
        version: Value(c.version),
        archived: Value(c.archived),
        localOnly: Value(localOnly),
      );

  /// Server list replaces the confirmed copy; customers created offline stay.
  Future<void> replaceCustomers(List<Customer> server) => db.transaction(
    () async {
      await (db.delete(db.localCustomers)
            ..where((c) => c.businessId.equals(_b) & c.localOnly.equals(false)))
          .go();
      await db.batch(
        (b) => b.insertAllOnConflictUpdate(db.localCustomers, [
          for (final c in server) _row(c),
        ]),
      );
    },
  );

  Future<void> saveCustomer(Customer c) =>
      db.into(db.localCustomers).insertOnConflictUpdate(_row(c));

  Future<void> saveEntries(List<LedgerEntry> entries) => db.batch(
    (b) => b.insertAllOnConflictUpdate(db.localEntries, [
      for (final e in entries)
        LocalEntriesCompanion.insert(
          businessId: _b,
          id: e.id,
          customerId: e.customerId,
          type: e.type.name.toUpperCase(),
          amount: e.amount.millimes,
          balanceAfter: Value(e.balanceAfter?.millimes),
          note: Value(e.note),
          reason: Value(e.reason),
          originalEntryId: Value(e.originalEntryId),
          reversedBy: Value(e.reversedBy),
          voiceId: Value(e.voiceId),
          occurredAt: e.occurredAt,
          recordedAt: Value(e.recordedAt),
        ),
    ]),
  );

  LedgerEntry _entry(LocalEntry e) => LedgerEntry(
    id: e.id,
    customerId: e.customerId,
    type: _type(e.type),
    amount: Money.ofMillimes(e.amount),
    occurredAt: e.occurredAt,
    note: e.note,
    reason: e.reason,
    originalEntryId: e.originalEntryId,
    reversedBy: e.reversedBy,
    voiceId: e.voiceId,
    recordedAt: e.recordedAt,
    balanceAfter: e.balanceAfter == null
        ? null
        : Money.ofMillimes(e.balanceAfter!),
  );

  LedgerEntry pendingEntry(OutboxData o) => LedgerEntry(
    id: o.opId,
    customerId: o.customerId,
    type: o.kind == 'credit' ? EntryType.credit : EntryType.payment,
    amount: Money.ofMillimes(o.amount!),
    occurredAt: o.occurredAt,
    note: o.note,
    voiceId: o.voiceId,
    status: o.state == 'rejected' ? SyncStatus.rejected : SyncStatus.pending,
  );

  /// Pending/rejected first, then the confirmed copy, newest first.
  Future<List<LedgerEntry>> entries(String customerId) async {
    final ops = (await pending(customerId: customerId))
        .where((o) => o.kind != 'customer')
        .toList()
        .reversed;
    final rows =
        await (db.select(db.localEntries)
              ..where(
                (e) =>
                    e.businessId.equals(_b) & e.customerId.equals(customerId),
              )
              ..orderBy([
                (e) => OrderingTerm.desc(e.recordedAt),
                (e) => OrderingTerm.desc(e.occurredAt),
              ]))
            .get();
    return [for (final o in ops) pendingEntry(o), ...rows.map(_entry)];
  }

  Future<LedgerEntry?> entry(String id) async {
    final row =
        await (db.select(db.localEntries)
              ..where((e) => e.businessId.equals(_b) & e.id.equals(id)))
            .getSingleOrNull();
    if (row != null) return _entry(row);
    final op = await (db.select(
      db.outbox,
    )..where((o) => o.opId.equals(id))).getSingleOrNull();
    return op == null || op.kind == 'customer' ? null : pendingEntry(op);
  }

  Future<void> enqueue(OutboxCompanion op, {Customer? newCustomer}) async {
    await db.transaction(() async {
      if (newCustomer != null) {
        await db
            .into(db.localCustomers)
            .insert(_row(newCustomer, localOnly: true));
      }
      // Same opId twice (double tap, retry): one row only.
      await db
          .into(db.outbox)
          .insert(
            op.copyWith(businessId: Value(_b)),
            mode: InsertMode.insertOrIgnore,
          );
    });
    onChange?.call();
  }

  Future<void> drop(String opId) async {
    await (db.delete(db.outbox)..where((o) => o.opId.equals(opId))).go();
    onChange?.call();
  }

  /// Server accepted the operation: confirmed copy updated and outbox row removed atomically.
  Future<void> confirm(String opId, LedgerResult r) async {
    await db.transaction(() async {
      await saveEntries([r.entry]);
      await (db.update(db.localCustomers)..where(
            (c) => c.businessId.equals(_b) & c.id.equals(r.entry.customerId),
          ))
          .write(LocalCustomersCompanion(balance: Value(r.balance.millimes)));
      await (db.delete(db.outbox)..where((o) => o.opId.equals(opId))).go();
    });
    onChange?.call();
  }

  Future<void> confirmCustomer(String opId, Customer c) async {
    await db.transaction(() async {
      await saveCustomer(c);
      await (db.delete(db.outbox)..where((o) => o.opId.equals(opId))).go();
    });
    onChange?.call();
  }

  Future<void> reject(String opId, String code) async {
    await (db.update(db.outbox)..where((o) => o.opId.equals(opId))).write(
      OutboxCompanion(state: const Value('rejected'), errorCode: Value(code)),
    );
    onChange?.call();
  }

  /// UI 41: a recording made without network is kept on the device until it can be sent.
  Future<void> queueVoice(
    String clientVoiceId,
    String customerId,
    Uint8List wav,
    Duration length,
  ) async {
    await db
        .into(db.voiceQueue)
        .insertOnConflictUpdate(
          VoiceQueueCompanion.insert(
            businessId: _b,
            clientVoiceId: clientVoiceId,
            customerId: customerId,
            audio: wav,
            durationMs: length.inMilliseconds,
            createdAt: DateTime.now(),
          ),
        );
    onChange?.call();
  }

  Future<List<VoiceQueueData>> voices() =>
      (db.select(db.voiceQueue)..where((v) => v.businessId.equals(_b))).get();

  Future<void> dropVoice(String clientVoiceId) async {
    await (db.delete(
      db.voiceQueue,
    )..where((v) => v.clientVoiceId.equals(clientVoiceId))).go();
    onChange?.call();
  }

  Future<void> bumpAttempt(String opId) => db.customStatement(
    'update outbox set attempts = attempts + 1 where op_id = ?',
    [opId],
  );

  Future<void> saveSettings(String json) => db
      .into(db.localSettings)
      .insertOnConflictUpdate(
        LocalSettingsCompanion.insert(
          businessId: _b,
          json: json,
          savedAt: DateTime.now(),
        ),
      );

  /// After a confirmed logout: nothing of this account stays on the device.
  Future<void> wipe() => db.transaction(() async {
    await (db.delete(
      db.localCustomers,
    )..where((x) => x.businessId.equals(_b))).go();
    await (db.delete(
      db.localEntries,
    )..where((x) => x.businessId.equals(_b))).go();
    await (db.delete(db.outbox)..where((x) => x.businessId.equals(_b))).go();
    await (db.delete(
      db.localSettings,
    )..where((x) => x.businessId.equals(_b))).go();
    await (db.delete(
      db.voiceQueue,
    )..where((x) => x.businessId.equals(_b))).go();
    await (db.delete(db.syncMeta)..where((x) => x.businessId.equals(_b))).go();
  });

  Future<String?> cursor() async => (await (db.select(
    db.syncMeta,
  )..where((m) => m.businessId.equals(_b))).getSingleOrNull())?.cursor;

  Future<void> setCursor(String cursor) => db
      .into(db.syncMeta)
      .insertOnConflictUpdate(
        SyncMetaCompanion.insert(businessId: _b, cursor: cursor),
      );

  /// Pulled changes: upsert the confirmed copy; archived customers leave the list.
  Future<void> applyCustomers(List<Customer> changed) =>
      db.transaction(() async {
        for (final c in changed) {
          if (c.archived) {
            await (db.delete(
              db.localCustomers,
            )..where((x) => x.businessId.equals(_b) & x.id.equals(c.id))).go();
          } else {
            await saveCustomer(c);
          }
        }
      });

  Future<void> recreate(String opId, String newOpId) async {
    await db.transaction(() async {
      final o = await (db.select(
        db.outbox,
      )..where((x) => x.opId.equals(opId))).getSingle();
      await (db.delete(db.outbox)..where((x) => x.opId.equals(opId))).go();
      await db
          .into(db.outbox)
          .insert(
            o
                .toCompanion(false)
                .copyWith(
                  seq: const Value.absent(),
                  opId: Value(newOpId),
                  state: const Value('pending'),
                  errorCode: const Value(null),
                  attempts: const Value(0),
                ),
          );
    });
    onChange?.call();
  }

  Future<String?> settingsJson() async => (await (db.select(
    db.localSettings,
  )..where((s) => s.businessId.equals(_b))).getSingleOrNull())?.json;
}

/// Customers: read local-first; creation works offline (queued); edits need the network (V1).
class LocalFirstCustomersRepository implements CustomersRepository {
  LocalFirstCustomersRepository(this.remote, this.store, this.net);

  final CustomersRepository remote;
  final OfflineStore store;
  final Connectivity net;

  @override
  Future<List<Customer>> list() async {
    try {
      final server = await remote.list();
      net.report(null);
      await store.replaceCustomers(server);
    } catch (e) {
      net.report(e);
      if (!_offline(e)) rethrow;
      // First sign-in must be online: with an empty cache the error is shown.
      final cached = await store.customers();
      if (cached.isEmpty) rethrow;
      return cached;
    }
    return store.customers();
  }

  @override
  Future<Customer> get(String id) async {
    try {
      final c = await remote.get(id);
      net.report(null);
      await store.saveCustomer(c);
    } catch (e) {
      net.report(e);
      if (!_offline(e) && !(e is ApiError && e.status == 404)) rethrow;
    }
    return await store.customer(id) ?? (throw const ApiError('NOT_FOUND'));
  }

  @override
  Future<Customer> create({
    required String id,
    required String name,
    String? phone,
    String? note,
  }) async {
    try {
      final c = await remote.create(
        id: id,
        name: name,
        phone: phone,
        note: note,
      );
      net.report(null);
      await store.saveCustomer(c);
      return c;
    } catch (e) {
      net.report(e);
      if (!_retryLater(e)) rethrow;
      final c = Customer(id: id, name: name, phone: phone, note: note);
      await store.enqueue(
        OutboxCompanion.insert(
          businessId: '',
          opId: id,
          kind: 'customer',
          customerId: id,
          name: Value(name),
          phone: Value(phone),
          note: Value(note),
          occurredAt: DateTime.now(),
        ),
        newCustomer: c,
      );
      return Customer(
        id: id,
        name: name,
        phone: phone,
        note: note,
        localOnly: true,
      );
    }
  }

  @override
  Future<Customer> update(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  }) async {
    final u = await remote.update(
      c,
      name: name,
      phone: phone,
      note: note,
      archived: archived,
    );
    await store.saveCustomer(u);
    return u;
  }
}

/// Credits and payments are recorded on the device first and replayed with the same UUID.
/// Corrections need the network (V1: sensitive). Nothing is shown as confirmed before the server says so.
class LocalFirstLedgerRepository implements LedgerRepository {
  LocalFirstLedgerRepository(
    this.remote,
    this.store,
    this.net,
    this.profile, {
    this.kick,
  });

  final LedgerRepository remote;
  final OfflineStore store;
  final Connectivity net;

  /// Last known business profile, for the provisional limit check.
  final Future<BusinessProfile> Function() profile;

  /// Asks the sync engine to replay older pending operations.
  final void Function()? kick;

  Future<void> _enqueueCredit(
    String kind,
    String customerId,
    String opId,
    Money amount,
    String? note,
    DateTime at, [
    String? voiceId,
  ]) => store.enqueue(
    OutboxCompanion.insert(
      businessId: '',
      opId: opId,
      kind: kind,
      customerId: customerId,
      amount: Value(amount.millimes),
      note: Value(note),
      voiceId: Value(voiceId),
      occurredAt: at,
    ),
  );

  Future<LedgerResult> _write(
    String kind,
    String customerId,
    String opId,
    Money amount,
    String? note,
    String? voiceId,
  ) async {
    final at = DateTime.now();
    final older = (await store.pending()).where((o) => o.state == 'pending');
    // A voice still waiting on this device is linked after the credit (never blocks it).
    if (voiceId != null && voiceId.startsWith(pendingVoicePrefix)) {
      final clientVoiceId = voiceId.substring(pendingVoicePrefix.length);
      voiceId = null;
      await _enqueueCredit(kind, customerId, opId, amount, note, at);
      await store.enqueue(
        OutboxCompanion.insert(
          businessId: '',
          opId: 'voice-$opId',
          kind: 'voice',
          customerId: customerId,
          voiceId: Value(clientVoiceId),
          entryOpId: Value(opId),
          occurredAt: at,
        ),
      );
    } else {
      await _enqueueCredit(kind, customerId, opId, amount, note, at, voiceId);
    }
    // Causal order: with older operations still queued, this one waits its turn.
    if (older.every((o) => o.opId == opId)) {
      try {
        final r = kind == 'credit'
            ? await remote.credit(
                customerId,
                opId,
                amount,
                note: note,
                voiceId: voiceId,
                occurredAt: at,
              )
            : await remote.payment(
                customerId,
                opId,
                amount,
                note: note,
                occurredAt: at,
              );
        net.report(null);
        await store.confirm(opId, r);
        // e.g. its voice link
        if ((await store.pending()).isNotEmpty) kick?.call();
        return r;
      } catch (e) {
        net.report(e);
        if (!_retryLater(e)) {
          // Refused while online (limit, balance...): nothing is kept, the user corrects.
          await store.drop(opId);
          await store.drop('voice-$opId');
          rethrow;
        }
      }
    } else {
      kick?.call();
    }
    return _pendingResult(opId, customerId);
  }

  Future<LedgerResult> _pendingResult(String opId, String customerId) async {
    final c = await store.customer(customerId);
    final entry = (await store.entry(opId))!;
    final p = await profile();
    final balance = c?.balance ?? Money.zero;
    final status = p.statusFor(balance);
    return LedgerResult(
      entry: entry,
      balance: balance,
      alert: status == CustomerStatus.nearLimit,
      reached: status == CustomerStatus.blocked,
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
  }) => _write('credit', customerId, operationId, amount, note, voiceId);

  @override
  Future<LedgerResult> payment(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    DateTime? occurredAt,
  }) => _write('payment', customerId, operationId, amount, note, null);

  @override
  Future<LedgerResult> reverse(
    LedgerEntry credit,
    String operationId,
    String reason,
  ) async {
    final r = await remote.reverse(credit, operationId, reason);
    await store.confirm(operationId, r);
    return r;
  }

  @override
  Future<EntriesPage> history(String customerId, {String? cursor}) async {
    try {
      final page = await remote.history(customerId, cursor: cursor);
      net.report(null);
      await store.saveEntries(page.items);
      if (cursor != null) return page;
      final ops = (await store.entries(customerId))
          .where((e) => e.status != SyncStatus.confirmed);
      return EntriesPage([...ops, ...page.items], page.nextCursor);
    } catch (e) {
      net.report(e);
      if (!_offline(e)) rethrow;
      return EntriesPage(
        cursor == null ? await store.entries(customerId) : const [],
        null,
      );
    }
  }

  @override
  Future<LedgerEntry> entry(String entryId) async {
    try {
      final e = await remote.entry(entryId);
      net.report(null);
      return e;
    } catch (e) {
      net.report(e);
      final local = await store.entry(entryId);
      if (local != null &&
          (_offline(e) || (e is ApiError && e.status == 404))) {
        return local;
      }
      rethrow;
    }
  }
}

/// Business profile: cached for offline reading; changes need the network.
class LocalFirstBusinessRepository implements BusinessRepository {
  LocalFirstBusinessRepository(this.remote, this.store, this.net);
  final BusinessRepository remote;
  final OfflineStore store;
  final Connectivity net;

  static String _json(BusinessProfile p) => jsonEncode({
    'trade': p.trade,
    'language': p.language,
    'limitEnabled': p.limitEnabled,
    'limitAmount': p.limitAmount.toJson(),
    'version': p.version,
  });

  @override
  Future<BusinessProfile> load() async {
    try {
      final p = await remote.load();
      net.report(null);
      await store.saveSettings(_json(p));
      return p;
    } catch (e) {
      net.report(e);
      final cached = await store.settingsJson();
      if (!_offline(e) || cached == null) rethrow;
      return BusinessProfile.fromJson(
        jsonDecode(cached) as Map<String, dynamic>,
      );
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
    final p = await remote.update(
      current,
      limitEnabled: limitEnabled,
      limitAmount: limitAmount,
      language: language,
      trade: trade,
    );
    await store.saveSettings(_json(p));
    return p;
  }
}

/// Home totals: server figures online, local projection offline.
class LocalFirstDashboardRepository implements DashboardRepository {
  LocalFirstDashboardRepository(this.remote, this.store, this.net);
  final DashboardRepository remote;
  final OfflineStore store;
  final Connectivity net;

  @override
  Future<Dashboard> load() async {
    try {
      final d = await remote.load();
      net.report(null);
      return d;
    } catch (e) {
      net.report(e);
      if (!_offline(e)) rethrow;
      final all = await store.customers();
      final owing = all.where((c) => c.balance.millimes > 0).toList();
      return Dashboard(
        totalOwed: owing.fold(Money.zero, (s, c) => s + c.balance),
        debtors: owing.length,
        recent: all.take(5).toList(),
      );
    }
  }
}

class SyncState {
  const SyncState({this.pending = 0, this.rejected = 0, this.running = false});
  final int pending;
  final int rejected;
  final bool running;
}

/// Replays the outbox in order with the original UUIDs (server idempotency makes retries safe).
class OutboxSync extends Notifier<SyncState> {
  OfflineStore? _store() => ref.read(offlineStoreProvider);
  bool _busy = false;

  @override
  SyncState build() {
    Future.microtask(refresh);
    return const SyncState();
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final s = _store();
    if (s == null) return;
    final ops = await s.pending();
    final voices = (await s.voices()).length;
    if (!ref.mounted) return; // signed out / app closed while reading
    state = SyncState(
      pending: ops.where((o) => o.state == 'pending').length + voices,
      rejected: ops.where((o) => o.state == 'rejected').length,
      running: _busy,
    );
  }

  /// Voices first (a link needs its note), then the outbox in order, then other devices' changes.
  /// Returns true when nothing is left pending.
  Future<bool> flush() async {
    // A flush asked during another one runs right after it (the caller may have new work).
    while (_running != null) {
      await _running;
    }
    final run = _running = _flushOnce();
    try {
      return await run;
    } finally {
      _running = null;
    }
  }

  Future<bool>? _running;

  Future<bool> _flushOnce() async {
    final s = _store();
    if (s == null) return state.pending == 0;
    _busy = true;
    await refresh();
    if (!ref.mounted) return false;
    final net = ref.read(connectivityProvider.notifier);
    try {
      await _flushVoices(s);
      if (await _push(s)) await _pull(s);
      net.report(null);
    } catch (e) {
      net.report(e);
      if (!_retryLater(e)) rethrow;
    } finally {
      _busy = false;
      await refresh();
    }
    return ref.mounted && state.pending == 0;
  }

  /// False when something must wait (network, session, server busy).
  Future<bool> _push(OfflineStore s) async {
    final ops = (await s.pending()).where((o) => o.state == 'pending').toList();
    for (var i = 0; i < ops.length; i += 100) {
      if (!ref.mounted) return false;
      final batch = ops.sublist(i, i + 100 > ops.length ? ops.length : i + 100);
      for (final o in batch) {
        await s.bumpAttempt(o.opId);
      }
      final results = await ref.read(syncApiProvider).push(batch);
      for (final r in results) {
        final o = batch.firstWhere((x) => x.opId == r.opId);
        switch (r.outcome) {
          case PushOutcome.applied:
            if (o.kind == 'customer') {
              await s.confirmCustomer(o.opId, r.customer!);
            } else if (o.kind == 'voice') {
              await s.drop(o.opId);
            } else {
              await s.confirm(
                o.opId,
                LedgerResult(
                  entry: r.entry!,
                  balance: r.balance!,
                  alert: false,
                  reached: false,
                ),
              );
            }
          case PushOutcome.rejected:
            // A voice link is not financial: drop it quietly, the credit stands.
            o.kind == 'voice'
                ? await s.drop(o.opId)
                : await s.reject(o.opId, r.code ?? 'UNKNOWN');
          case PushOutcome.retry:
            return false;
        }
      }
    }
    return true;
  }

  Future<void> _pull(OfflineStore s) async {
    var cursor = await s.cursor();
    var changed = false;
    var settings = false;
    while (ref.mounted) {
      final api = ref.read(syncApiProvider);
      final ch = cursor == null
          ? await api.bootstrap()
          : await api.pull(cursor);
      if (ch.snapshot) {
        await s.replaceCustomers(ch.customers);
      } else {
        await s.applyCustomers(ch.customers);
      }
      await s.saveEntries(ch.entries);
      if (ch.settings != null) {
        await s.saveSettings(jsonEncode(ch.settings));
        settings = true;
      }
      await s.setCursor(ch.cursor);
      changed |=
          ch.snapshot || ch.customers.isNotEmpty || ch.entries.isNotEmpty;
      cursor = ch.cursor;
      if (!ch.hasMore) break;
    }
    if (!ref.mounted) return;
    if (changed) ref.invalidate(customersProvider);
    if (settings) ref.invalidate(businessProfileProvider);
  }

  /// UI 31 « Recréer » : same data under a new UUID, for an operation refused earlier
  /// (e.g. after the limit was raised). The refused one is removed.
  Future<void> recreate(String opId) async {
    final s = _store();
    if (s == null) return;
    await s.recreate(opId, const Uuid().v4());
    await flush();
  }

  /// Same clientVoiceId = same server note, so a resend after a crash is harmless.
  Future<void> _flushVoices(OfflineStore s) async {
    for (final v in await s.voices()) {
      if (!ref.mounted) return;
      try {
        await ref
            .read(voiceRepositoryProvider)
            .upload(
              v.clientVoiceId,
              v.audio,
              Duration(milliseconds: v.durationMs),
              consent: true, // consent was given before recording
            );
        await s.dropVoice(v.clientVoiceId);
      } catch (e) {
        if (_retryLater(e)) return;
        await s.dropVoice(
          v.clientVoiceId,
        ); // quota/consent refusal: manual note stays
      }
    }
  }

  /// A rejected operation is removed by the user (it never counted in the confirmed balance).
  Future<void> dismiss(String opId) async {
    await _store()?.drop(opId);
    await refresh();
  }
}
