import 'package:dio/dio.dart';

import '../../../core/sync/offline.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/models.dart';
import '../../../core/network/api_error.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';

abstract class CustomersRepository {
  Future<List<Customer>> list();
  Future<Customer> get(String id);
  Future<Customer> create({
    required String id,
    required String name,
    String? phone,
    String? note,
  });
  Future<Customer> update(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  });
}

class HttpCustomersRepository implements CustomersRepository {
  HttpCustomersRepository(this.dio);
  final Dio dio;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<List<Customer>> list() => _call(() async {
    final out = <Customer>[];
    String? cursor;
    do {
      final r = await dio.get(
        '/customers',
        queryParameters: {'limit': 100, 'cursor': ?cursor},
      );
      final page = r.data as Map<String, dynamic>;
      out.addAll(
        (page['items'] as List).map(
          (j) => Customer.fromJson(j as Map<String, dynamic>),
        ),
      );
      cursor = page['nextCursor'] as String?;
    } while (cursor != null);
    return out;
  });

  @override
  Future<Customer> get(String id) => _call(
    () async => Customer.fromJson(
      (await dio.get('/customers/$id')).data as Map<String, dynamic>,
    ),
  );

  @override
  Future<Customer> create({
    required String id,
    required String name,
    String? phone,
    String? note,
  }) => _call(
    () async => Customer.fromJson(
      (await dio.post(
            '/customers',
            data: {'id': id, 'name': name, 'phone': phone, 'note': note},
          )).data
          as Map<String, dynamic>,
    ),
  );

  @override
  Future<Customer> update(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  }) => _call(
    () async => Customer.fromJson(
      (await dio.patch(
            '/customers/${c.id}',
            data: {
              'version': c.version,
              'name': ?name,
              'phone': ?phone,
              'note': ?note,
              'archived': ?archived,
            },
          )).data
          as Map<String, dynamic>,
    ),
  );
}

final remoteCustomersRepositoryProvider = Provider<CustomersRepository>(
  (ref) => HttpCustomersRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

/// Local-first on native (P13), plain HTTP on the Web.
final customersRepositoryProvider = Provider<CustomersRepository>((ref) {
  final remote = ref.watch(remoteCustomersRepositoryProvider);
  final store = ref.watch(offlineStoreProvider);
  return store == null
      ? remote
      : LocalFirstCustomersRepository(
          remote,
          store,
          ref.read(connectivityProvider.notifier),
        );
});

/// Cached customer list; searches run locally on it. P13 swaps the source for Drift.
final customersProvider =
    AsyncNotifierProvider<CustomersNotifier, List<Customer>>(
      CustomersNotifier.new,
    );

class CustomersNotifier extends AsyncNotifier<List<Customer>> {
  CustomersRepository get _repo => ref.read(customersRepositoryProvider);

  @override
  Future<List<Customer>> build() {
    final auth = ref.watch(authProvider);
    if (auth is! SignedIn) return Future.value(const []);
    return _repo.list();
  }

  Future<Customer> create({
    required String name,
    String? phone,
    String? note,
  }) async {
    // Client UUID: a retry after a timeout replays the same id, never a duplicate.
    final c = await _repo.create(
      id: const Uuid().v4(),
      name: name,
      phone: phone,
      note: note,
    );
    _upsert(c);
    return c;
  }

  Future<Customer> edit(
    Customer c, {
    String? name,
    String? phone,
    String? note,
    bool? archived,
  }) async {
    final updated = await _repo.update(
      c,
      name: name,
      phone: phone,
      note: note,
      archived: archived,
    );
    _upsert(updated);
    return updated;
  }

  /// Replace one customer in the cache (also used after credits/payments).
  void upsert(Customer c) => _upsert(c);

  void _upsert(Customer c) {
    final list = [...?state.value]..removeWhere((x) => x.id == c.id);
    if (!c.archived) list.add(c);
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    state = AsyncData(list);
  }
}
