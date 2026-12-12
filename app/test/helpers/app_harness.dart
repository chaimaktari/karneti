import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/router/app_router.dart';
import 'package:karneti/core/storage/local_db.dart';
import 'package:karneti/features/auth/auth_controller.dart';
import 'package:karneti/features/business/business_profile.dart';
import 'package:karneti/features/credits/data/ledger_repository.dart';
import 'package:karneti/features/customers/data/customers_repository.dart';
import 'package:karneti/features/home/home_screen.dart';
import 'package:karneti/features/voice/data/extraction_repository.dart';
import 'package:karneti/features/settings/local_lock.dart';
import 'package:karneti/features/statements/statement_pdf.dart';
import 'package:karneti/features/statements/statement_repository.dart';
import 'package:karneti/features/statements/statement_screen.dart';
import 'package:karneti/features/voice/data/voice_repository.dart';
import 'package:karneti/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

PdfFonts? _fonts;

/// Signed-in app with fake repositories; extra overrides per module.
class Harness {
  Harness({List<Customer>? customers, this.extra = const []})
    : customers = FakeCustomersRepository(customers);

  final FakeCustomersRepository customers;
  final business = FakeBusinessRepository();
  final ledger = FakeLedgerRepository();
  late final dashboard = FakeDashboardRepository(customers);
  final voice = FakeVoiceRepository();
  final recorder = FakeRecorder();
  final player = FakePlayer();
  final auth = FakeAuthRepository(restored: testMe);
  final vault = MemoryLockVault();
  final statements = FakeStatementRepository();
  final pdf = FakePdfShare();
  final biometrics = FakeBiometrics();
  DateTime now = DateTime.utc(2026, 12, 12, 9);
  final List<Override> extra;
  Map<String, Object> prefs = {};
  late ProviderContainer container;

  GoRouter get router => container.read(routerProvider);
  String get location =>
      router.routerDelegate.currentConfiguration.matches.last.matchedLocation;

  Future<void> pump(
    WidgetTester t, {
    Size size = const Size(390, 900),
    String? at,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    // Asset loading is real I/O: do it once outside the fake clock.
    final fonts = _fonts ??= await t.runAsync(PdfFonts.load);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        businessRepositoryProvider.overrideWithValue(business),
        customersRepositoryProvider.overrideWithValue(customers),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        dashboardRepositoryProvider.overrideWithValue(dashboard),
        voiceRepositoryProvider.overrideWithValue(voice),
        voiceRecorderProvider.overrideWithValue(recorder),
        voicePlayerProvider.overrideWithValue(player),
        extractionRepositoryProvider.overrideWithValue(
          FakeExtractionRepository(),
        ),
        // Widget tests talk to the fakes directly; offline behaviour is covered in offline_test.
        localDbProvider.overrideWithValue(null),
        lockVaultProvider.overrideWithValue(vault),
        statementRepositoryProvider.overrideWithValue(statements),
        pdfShareProvider.overrideWithValue(pdf),
        pdfFontsProvider.overrideWith((ref) async => fonts!),
        statementClockProvider.overrideWithValue(() => now),
        biometricsProvider.overrideWithValue(biometrics),
        lockClockProvider.overrideWithValue(() => now),
        pinHasherProvider.overrideWithValue(const PinHasher(iterations: 10)),
        ...extra,
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const KarnetiApp(),
      ),
    );
    await t.pumpAndSettle();
    if (at != null) {
      router.go(at);
      await t.pumpAndSettle();
    }
  }
}
