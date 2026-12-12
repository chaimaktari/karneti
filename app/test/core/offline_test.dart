import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/core/storage/local_db.dart';
import 'package:karneti/core/sync/offline.dart';
import 'package:karneti/core/sync/sync_api.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/business/business_profile.dart';
import 'package:karneti/features/credits/data/ledger_repository.dart';
import 'package:karneti/features/customers/data/customers_repository.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:karneti/features/voice/data/voice_repository.dart';

import '../helpers/fakes.dart';

const _net = ApiError(ApiError.network);

/// The fake server, plus a switch for "airplane mode".
class Server {
  bool offline = false;
  ApiError? refuse;
  Money? limit;
  final seen = <String>{};
  final voiceLinks = <String>[];
  final customers = FakeCustomersRepository([cust('a', 'Ahmed', '75')]);
  final ledger = FakeLedgerRepository();
  final balances = <String, Money>{'a': Money.parse('75')};

  Server() {
    ledger.balanceOf = (id) => balances[id] ?? Money.zero;
  }
}

class _Customers implements CustomersRepository {
  _Customers(this.s);
  final Server s;
  void _check() {
    if (s.offline) throw _net;
  }

  @override
  Future<List<Customer>> list() async {
    _check();
    return [
      for (final c in await s.customers.list())
        Customer(
          id: c.id,
          name: c.name,
          balance: s.balances[c.id] ?? Money.zero,
        ),
    ];
  }

  @override
  Future<Customer> get(String id) async {
    _check();
    return (await list()).firstWhere((c) => c.id == id);
  }

  @override
  Future<Customer> create({
    required String id,
    required String name,
    String? phone,
    String? note,
  }) async {
    _check();
    if (s.refuse != null) throw s.refuse!;
    return s.customers.create(id: id, name: name, phone: phone, note: note);
  }

  @override
  Future<Customer> update(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  }) async {
    _check();
    return s.customers.update(c, name: name);
  }
}

class ServerLedger implements LedgerRepository {
  ServerLedger(this.s);
  final Server s;
  Set<String> get seen => s.seen;

  Future<LedgerResult> _op(
    String kind,
    String c,
    String op,
    Money amount,
    String? note,
  ) async {
    if (s.offline) throw _net;
    if (s.refuse != null) throw s.refuse!;
    if (!s.customers.items.any((x) => x.id == c)) {
      throw const ApiError('NOT_FOUND', status: 404);
    }
    if (kind == 'credit' &&
        s.limit != null &&
        (s.balances[c]! + amount).millimes > s.limit!.millimes &&
        !seen.contains(op)) {
      throw const ApiError('CREDIT_LIMIT_EXCEEDED', status: 409);
    }
    // Server idempotency: the same UUID twice is applied once.
    if (!seen.add(op)) {
      return s.ledger.entries.isEmpty
          ? throw StateError('no entry')
          : LedgerResult(
              entry: s.ledger.entries.last,
              balance: s.balances[c]!,
              alert: false,
              reached: false,
            );
    }
    final r = kind == 'credit'
        ? await s.ledger.credit(c, op, amount, note: note)
        : await s.ledger.payment(c, op, amount, note: note);
    s.balances[c] = r.balance;
    return r;
  }

  @override
  Future<LedgerResult> credit(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    String? voiceId,
    DateTime? occurredAt,
  }) => _op('credit', customerId, operationId, amount, note);

  @override
  Future<LedgerResult> payment(
    String customerId,
    String operationId,
    Money amount, {
    String? note,
    DateTime? occurredAt,
  }) => _op('payment', customerId, operationId, amount, note);

  @override
  Future<LedgerResult> reverse(LedgerEntry c, String o, String r) async {
    if (s.offline) throw _net;
    return s.ledger.reverse(c, o, r);
  }

  @override
  Future<EntriesPage> history(String customerId, {String? cursor}) async {
    if (s.offline) throw _net;
    return s.ledger.history(customerId, cursor: cursor);
  }

  @override
  Future<LedgerEntry> entry(String entryId) async {
    if (s.offline) throw _net;
    return s.ledger.entry(entryId);
  }
}

class App {
  App(this.server, this.db, {String business = 'b1'}) {
    c = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(restored: testMe),
        ),
        remoteBusinessRepositoryProvider.overrideWithValue(
          FakeBusinessRepository(),
        ),
        remoteCustomersRepositoryProvider.overrideWithValue(_Customers(server)),
        remoteLedgerRepositoryProvider.overrideWithValue(ledger),
        syncApiProvider.overrideWithValue(
          FakeSyncApi(server, _Customers(server), ledger),
        ),
        localDbProvider.overrideWithValue(db),
        lockVaultProvider.overrideWithValue(MemoryLockVault()),
        voiceRepositoryProvider.overrideWithValue(voice),
        offlineStoreProvider.overrideWith(
          (ref) => OfflineStore(
            db,
            () => business,
            onChange: () => ref.read(outboxSyncProvider.notifier).refresh(),
          ),
        ),
      ],
    );
  }

  final Server server;
  final LocalDb db;
  late final ProviderContainer c;
  late final ServerLedger ledger = ServerLedger(server);
  final voice = FakeVoiceRepository();

  CustomersRepository get customers => c.read(customersRepositoryProvider);
  LedgerRepository get book => c.read(ledgerRepositoryProvider);
  OutboxSync get sync => c.read(outboxSyncProvider.notifier);
  OfflineStore get store => c.read(offlineStoreProvider)!;

  Future<Customer> ahmed() async =>
      (await customers.list()).firstWhere((x) => x.id == 'a');
}

void main() {
  late Server server;
  late LocalDb db;
  late App app;

  setUp(() async {
    server = Server();
    db = LocalDb(NativeDatabase.memory());
    app = App(server, db);
    await app.customers.list(); // first sign-in is online: cache filled
  });
  tearDown(() async {
    app.c.dispose();
    await db.close();
  });

  test(
    'airplane mode: credit + payment kept on the device, projection separate',
    () async {
      server.offline = true;
      final r = await app.book.credit(
        'a',
        'op-1',
        Money.parse('20'),
        note: 'pain',
      );
      expect(r.entry.status, SyncStatus.pending);
      expect(r.balance, Money.parse('95'));
      await app.book.payment('a', 'op-2', Money.parse('10'));

      final a = await app.ahmed();
      expect(a.balance, Money.parse('85'), reason: 'local projection');
      expect(a.confirmedBalance, Money.parse('75'), reason: 'server-confirmed');
      final history = await app.book.history('a');
      expect(history.items.take(2).map((e) => e.status), [
        SyncStatus.pending,
        SyncStatus.pending,
      ]);
      expect(server.ledger.ops, isEmpty, reason: 'no fake confirmation');
      await app.sync.refresh();
      expect(app.c.read(outboxSyncProvider).pending, 2);
      expect(app.c.read(connectivityProvider), isFalse);
    },
  );

  test('kill and restart: nothing pending is lost, replay in order with the same UUIDs', () async {
    final dir = await Directory.systemTemp.createTemp('karneti');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/k.sqlite');
    final db1 = LocalDb(NativeDatabase(file));
    final first = App(server, db1);
    await first.customers.list();
    server.offline = true;
    await first.book.credit('a', 'op-1', Money.parse('20'));
    await first.book.payment('a', 'op-2', Money.parse('5'));
    first.c.dispose();
    await db1.close(); // process killed

    final db2 = LocalDb(NativeDatabase(file));
    addTearDown(db2.close);
    final second = App(server, db2);
    addTearDown(second.c.dispose);
    expect((await second.ahmed()).balance, Money.parse('90'));
    server.offline = false;
    expect(await second.sync.flush(), isTrue);
    expect(server.ledger.ops, ['a:op-1:20.000:null', 'pay:a:op-2:5.000']);
    final a = await second.ahmed();
    expect(a.balance, Money.parse('90'));
    expect(a.confirmedBalance, isNull);
    expect(await second.store.pending(), isEmpty);
  });

  test(
    'duplicates: same UUID queued twice and replayed twice is applied once',
    () async {
      server.offline = true;
      await app.book.credit('a', 'op-1', Money.parse('20'));
      await app.book.credit('a', 'op-1', Money.parse('20'));
      expect(await app.store.pending(), hasLength(1));
      server.offline = false;
      await app.sync.flush();
      await app.sync.flush();
      expect(server.ledger.ops, hasLength(1));
      expect(server.balances['a'], Money.parse('95'));
    },
  );

  test('refused while online: nothing kept, error shown', () async {
    server.refuse = const ApiError('CREDIT_LIMIT_EXCEEDED', status: 409);
    await expectLater(
      app.book.credit('a', 'op-1', Money.parse('50')),
      throwsA(isA<ApiError>()),
    );
    expect(await app.store.pending(), isEmpty);
    expect((await app.ahmed()).balance, Money.parse('75'));
  });

  test(
    'refused at replay: visible as rejected, never in the balance, removable',
    () async {
      server.offline = true;
      await app.book.credit('a', 'op-1', Money.parse('50'));
      server
        ..offline = false
        ..refuse = const ApiError('CREDIT_LIMIT_EXCEEDED', status: 409);
      await app.sync.flush();
      final s = app.c.read(outboxSyncProvider);
      expect((s.pending, s.rejected), (0, 1));
      final a = await app.ahmed();
      expect(a.balance, Money.parse('75'));
      expect(
        (await app.book.history('a')).items.first.status,
        SyncStatus.rejected,
      );
      await app.sync.dismiss('op-1');
      expect(await app.store.pending(), isEmpty);
    },
  );

  test('session expired while offline: operations stay pending', () async {
    server.offline = true;
    await app.book.credit('a', 'op-1', Money.parse('20'));
    server
      ..offline = false
      ..refuse = const ApiError('SESSION_EXPIRED', status: 401);
    expect(await app.sync.flush(), isFalse);
    expect((await app.store.pending()).single.state, 'pending');
    server.refuse = null;
    expect(await app.sync.flush(), isTrue);
  });

  test('customer created offline is sent before its credit', () async {
    server.offline = true;
    final c = await app.customers.create(id: 'n', name: 'Hamza');
    expect(c.localOnly, isTrue);
    await app.book.credit('n', 'op-1', Money.parse('12'));
    expect((await app.customers.list()).map((x) => x.name), contains('Hamza'));
    server.offline = false;
    expect(await app.sync.flush(), isTrue);
    expect(server.customers.created, ['n']);
    expect(server.ledger.ops.single, startsWith('n:op-1:12.000'));
  });

  test('a refused customer takes its operations with it', () async {
    server.offline = true;
    await app.customers.create(id: 'n', name: 'Hamza');
    await app.book.credit('n', 'op-1', Money.parse('12'));
    server
      ..offline = false
      ..refuse = const ApiError('VALIDATION_FAILED', status: 400);
    await app.sync.flush();
    final ops = await app.store.pending();
    expect(ops.map((o) => (o.opId, o.state, o.errorCode)), [
      ('n', 'rejected', 'VALIDATION_FAILED'),
      ('op-1', 'rejected', 'CUSTOMER_REJECTED'),
    ]);
  });

  test('another account on the same device sees none of it', () async {
    server.offline = true;
    await app.book.credit('a', 'op-1', Money.parse('20'));
    final other = App(server, db, business: 'b2');
    addTearDown(other.c.dispose);
    expect(await other.store.customers(), isEmpty);
    expect(await other.store.pending(), isEmpty);
    expect(
      other.customers.list(),
      throwsA(isA<ApiError>()),
      reason: 'first sign-in needs the network',
    );
  });

  test('settings are read from the copy while offline', () async {
    final p = await app.c.read(businessRepositoryProvider).load();
    server.offline = true;
    final offlineRepo = LocalFirstBusinessRepository(
      _OfflineBusiness(),
      app.store,
      app.c.read(connectivityProvider.notifier),
    );
    final cached = await offlineRepo.load();
    expect(cached.limitAmount, p.limitAmount);
    expect(cached.version, p.version);
  });

  test('disk failure: the operation is not reported as saved', () async {
    server.offline = true;
    await db.close();
    await expectLater(
      app.book.credit('a', 'op-1', Money.parse('20')),
      throwsA(anything),
    );
    expect(server.ledger.ops, isEmpty);
  });

  test(
    'UI 41: a voice recorded offline survives and is sent once later',
    () async {
      await app.store.queueVoice(
        'vc-1',
        'a',
        Uint8List.fromList(List.filled(32, 1)),
        const Duration(seconds: 3),
      );
      await app.sync.refresh();
      expect(app.c.read(outboxSyncProvider).pending, 1);
      app.voice.uploadErrors.add(_net);
      await app.sync.flush();
      expect(
        await app.store.voices(),
        hasLength(1),
        reason: 'kept while offline',
      );
      await app.sync.flush();
      expect(app.voice.uploads, ['vc-1:3:true:32', 'vc-1:3:true:32']);
      expect(await app.store.voices(), isEmpty);
      expect(app.c.read(outboxSyncProvider).pending, 0);
    },
  );

  group('P14 multi-device', () {
    test('two devices at 95 add 4 each (limit 100): one confirmed, the other to verify', () async {
      server
        ..balances['a'] = Money.parse('95')
        ..limit = Money.parse('100');
      final dbB = LocalDb(NativeDatabase.memory());
      addTearDown(dbB.close);
      final b = App(server, dbB);
      addTearDown(b.c.dispose);
      await app.customers.list();
      await b.customers.list();
      server.offline = true;
      await app.book.credit('a', 'op-A', Money.parse('4'));
      await b.book.credit('a', 'op-B', Money.parse('4'));
      server.offline = false;
      expect(await app.sync.flush(), isTrue);
      await b.sync.flush();
      expect(server.balances['a'], Money.parse('99'));
      final rejected = (await b.store.pending()).single;
      expect(
        (rejected.opId, rejected.state, rejected.errorCode),
        ('op-B', 'rejected', 'CREDIT_LIMIT_EXCEEDED'),
      );
      // B now shows A's credit (pulled) and never counts its own refused one.
      final ahmed = await b.ahmed();
      expect(ahmed.balance, Money.parse('99'));
      expect(ahmed.confirmedBalance, isNull);
      expect(b.c.read(outboxSyncProvider).rejected, 1);

      // The shop raises its limit; « Refaire » sends the same data under a new UUID.
      server.limit = Money.parse('200');
      await b.sync.recreate('op-B');
      expect(await b.store.pending(), isEmpty);
      expect(server.balances['a'], Money.parse('103'));
      expect(server.ledger.ops.last, isNot(contains('op-B')));
    });

    test(
      'voice recorded offline is linked to its credit after both are sent',
      () async {
        server.offline = true;
        await app.book.credit(
          'a',
          'op-1',
          Money.parse('20'),
          voiceId: '${pendingVoicePrefix}vc-1',
        );
        final ops = await app.store.pending();
        expect(ops.map((o) => (o.kind, o.voiceId, o.entryOpId)), [
          ('credit', null, null),
          ('voice', 'vc-1', 'op-1'),
        ]);
        server.offline = false;
        expect(await app.sync.flush(), isTrue);
        expect(server.voiceLinks, ['vc-1->op-1']);
        expect(server.ledger.ops.single, 'a:op-1:20.000:null');
      },
    );

    test('upgrade from schema v1 keeps pending operations', () async {
      final dir = await Directory.systemTemp.createTemp('karneti');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/k.sqlite');
      final old = LocalDb(NativeDatabase(file));
      final first = App(server, old);
      await first.customers.list();
      server.offline = true;
      await first.book.credit('a', 'op-1', Money.parse('20'));
      // Turn the file back into a v1 database.
      await old.customStatement('drop table sync_meta');
      await old.customStatement('alter table outbox drop column entry_op_id');
      await old.customStatement('pragma user_version = 1');
      first.c.dispose();
      await old.close();

      final upgraded = LocalDb(NativeDatabase(file));
      addTearDown(upgraded.close);
      final second = App(server, upgraded);
      addTearDown(second.c.dispose);
      expect((await second.store.pending()).single.opId, 'op-1');
      server.offline = false;
      expect(await second.sync.flush(), isTrue);
      expect(await second.store.cursor(), 'c');
    });
  });

  group('P15 logout', () {
    test('a confirmed logout leaves nothing of this account; another account keeps its data', () async {
      final other = App(server, db, business: 'b2');
      addTearDown(other.c.dispose);
      await other.customers.list();
      server.offline = true;
      await other.book.credit('a', 'op-b2', Money.parse('1'));
      server.offline = false;
      await app.book.payment('a', 'op-1', Money.parse('5'));
      await app.store.saveSettings('{}');

      while (app.c.read(authProvider) is! SignedIn) {
        await Future<void>.delayed(Duration.zero);
      }
      await app.c.read(authProvider.notifier).logout();
      expect(app.c.read(authProvider), isA<SignedOut>());

      // Restart after logout: the cache is not readable any more.
      final again = App(server, db);
      addTearDown(again.c.dispose);
      expect(await again.store.customers(), isEmpty);
      expect(await again.store.entries('a'), isEmpty);
      expect(await again.store.settingsJson(), isNull);
      expect(await again.store.cursor(), isNull);
      // The other account on this device is untouched (and still pending).
      expect((await other.store.pending()).single.opId, 'op-b2');
      expect(await other.store.customers(), isNotEmpty);
    });

    test('offline logout keeps the session and the data', () async {
      final auth = app.c.read(authRepositoryProvider) as FakeAuthRepository;
      while (app.c.read(authProvider) is! SignedIn) {
        await Future<void>.delayed(Duration.zero);
      }
      auth.failWith = _net;
      await expectLater(
        app.c.read(authProvider.notifier).logout(),
        throwsA(isA<ApiError>()),
      );
      expect(app.c.read(authProvider), isA<SignedIn>());
      expect(await app.store.customers(), isNotEmpty);
    });
  });
}

/// The server side of /sync: same rules as SyncService (order, dependency, retry stop).
class FakeSyncApi implements SyncApi {
  FakeSyncApi(this.s, this.customers, this.ledger);
  final Server s;
  final CustomersRepository customers;
  final LedgerRepository ledger;

  @override
  Future<SyncChanges> bootstrap() async => SyncChanges(
    customers: await customers.list(),
    cursor: 'c',
    snapshot: true,
  );

  @override
  Future<SyncChanges> pull(String cursor) async =>
      SyncChanges(customers: await customers.list(), cursor: cursor);

  @override
  Future<List<PushResult>> push(List<OutboxData> ops) async {
    if (s.offline) throw _net;
    final out = <PushResult>[];
    final refused = <String>{};
    var stop = false;
    for (final o in ops) {
      if (stop) {
        out.add(PushResult(o.opId, PushOutcome.retry, code: 'NOT_PROCESSED'));
        continue;
      }
      if (refused.contains(o.customerId)) {
        out.add(
          PushResult(o.opId, PushOutcome.rejected, code: 'CUSTOMER_REJECTED'),
        );
        continue;
      }
      try {
        switch (o.kind) {
          case 'customer':
            final c = await customers.create(id: o.customerId, name: o.name!);
            out.add(PushResult(o.opId, PushOutcome.applied, customer: c));
          case 'voice':
            s.voiceLinks.add('${o.voiceId}->${o.entryOpId}');
            out.add(PushResult(o.opId, PushOutcome.applied));
          default:
            final amount = Money.ofMillimes(o.amount!);
            final r = o.kind == 'credit'
                ? await ledger.credit(
                    o.customerId,
                    o.opId,
                    amount,
                    note: o.note,
                  )
                : await ledger.payment(
                    o.customerId,
                    o.opId,
                    amount,
                    note: o.note,
                  );
            out.add(
              PushResult(
                o.opId,
                PushOutcome.applied,
                entry: r.entry,
                balance: r.balance,
              ),
            );
        }
      } on ApiError catch (e) {
        final later =
            e.status == 401 || e.status == 429 || (e.status ?? 0) >= 500;
        if (later) {
          stop = true;
          out.add(PushResult(o.opId, PushOutcome.retry, code: e.code));
        } else {
          if (o.kind == 'customer') refused.add(o.customerId);
          out.add(PushResult(o.opId, PushOutcome.rejected, code: e.code));
        }
      }
    }
    return out;
  }
}

class _OfflineBusiness implements BusinessRepository {
  @override
  Future<BusinessProfile> load() async => throw _net;
  @override
  Future<BusinessProfile> update(
    BusinessProfile current, {
    bool? limitEnabled,
    Money? limitAmount,
    String? language,
    String? trade,
  }) async => throw _net;
}
