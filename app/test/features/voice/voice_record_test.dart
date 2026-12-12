import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/domain/models.dart';
import 'package:karneti/core/money/money.dart';
import 'package:karneti/core/network/api_error.dart';
import 'package:karneti/features/voice/data/voice_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fakes.dart';

void main() {
  final seed = [cust('a', 'Ahmed', '75')];

  Future<Harness> openCredit(WidgetTester t) async {
    final h = Harness(customers: seed);
    h.ledger.balanceOf = (id) => Money.parse('75');
    await h.pump(t, size: const Size(390, 1400), at: '/customers/a/credit');
    await t.enterText(find.byType(TextField).at(0), '20');
    await t.pump();
    await t.tap(find.text('Enregistrer un vocal'));
    await t.pumpAndSettle();
    return h;
  }

  Future<void> record(WidgetTester t, {bool accept = true}) async {
    await t.tap(find.text('Commencer l’enregistrement'));
    await t.pumpAndSettle();
    expect(find.text('Envoyer le vocal ?'), findsOneWidget);
    await t.tap(find.text(accept ? 'J’accepte' : 'Annuler').last);
    await t.pumpAndSettle();
  }

  test('wav header is a valid 16 kHz mono PCM container', () {
    final wav = wavFromPcm16(Uint8List(32000), 16000);
    final b = ByteData.sublistView(wav);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(b.getUint32(24, Endian.little), 16000);
    expect(b.getUint16(22, Endian.little), 1);
    expect(b.getUint32(40, Endian.little), 32000);
    expect(wav.length, 44 + 32000);
  });

  testWidgets('UI 36 → 37 → 13: note filled, amount untouched, voice linked', (
    t,
  ) async {
    final h = await openCredit(t);
    expect(find.text('Ahmed • Ajouter un crédit 20,000 DT'), findsOneWidget);
    await record(t);
    expect(h.recorder.recording, isTrue);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('00:03'), findsOneWidget);
    await t.tap(find.text('Arrêter l’enregistrement'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(h.voice.uploads.single, contains(':3:true:'));
    expect(find.text('Vérifier le vocal'), findsOneWidget);
    expect(find.text('zouz kilo tmatem, thletha khobz'), findsOneWidget);
    expect(find.text('Réécouter le vocal'), findsOneWidget);
    await t.tap(find.text('Réécouter le vocal'));
    await t.pumpAndSettle();
    expect(h.player.played, hasLength(1));

    await t.tap(find.text('Utiliser cette note'));
    await t.pumpAndSettle();
    expect(h.voice.reviews.single, 'v1:zouz kilo tmatem, thletha khobz:1');
    expect(find.text('Ajouter un crédit'), findsWidgets);
    expect(find.text('zouz kilo tmatem, thletha khobz'), findsOneWidget);
    expect(find.text('95,000 DT'), findsOneWidget, reason: 'amount draft kept');

    await t.tap(find.widgetWithText(FilledButton, 'Enregistrer le crédit'));
    await t.pumpAndSettle();
    expect(
      h.ledger.ops.single,
      endsWith(':20.000:zouz kilo tmatem, thletha khobz:v1'),
    );
  });

  testWidgets('consent declined: nothing recorded, nothing sent', (t) async {
    final h = await openCredit(t);
    await record(t, accept: false);
    expect(h.recorder.recording, isFalse);
    expect(h.voice.uploads, isEmpty);
  });

  testWidgets('microphone refused: manual note fallback', (t) async {
    final h = await openCredit(t);
    h.recorder.startError = MicrophoneDenied();
    await record(t);
    expect(
      find.text('Micro refusé. Vous pouvez écrire la note à la main.'),
      findsOneWidget,
    );
    await t.tap(find.text('Écrire la note'));
    await t.pumpAndSettle();
    expect(find.text('Note des achats (facultative)'), findsOneWidget);
    expect(h.voice.uploads, isEmpty);
  });

  testWidgets('unsupported platform: manual note fallback', (t) async {
    final h = await openCredit(t);
    h.recorder.startError = RecordingUnsupported();
    await record(t);
    expect(
      find.textContaining('pas disponible sur cet appareil'),
      findsOneWidget,
    );
  });

  testWidgets('cancel while recording discards the audio', (t) async {
    final h = await openCredit(t);
    await record(t);
    await t.tap(find.text('Annuler'));
    await t.pumpAndSettle();
    expect(h.recorder.cancels, 1);
    expect(h.voice.uploads, isEmpty);
    expect(find.text('95,000 DT'), findsOneWidget);
  });

  testWidgets('UI 41: offline keeps the audio, resend reuses the same id', (
    t,
  ) async {
    final h = await openCredit(t);
    h.voice.uploadErrors.add(const ApiError(ApiError.network));
    await record(t);
    await t.tap(find.text('Arrêter l’enregistrement'));
    await t.pumpAndSettle();
    expect(find.textContaining('Transcription en attente'), findsOneWidget);
    await t.tap(find.text('Réessayer l’envoi'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(h.voice.uploads, hasLength(2));
    expect(
      h.voice.uploads[0].split(':').first,
      h.voice.uploads[1].split(':').first,
    );
    expect(find.text('Vérifier le vocal'), findsOneWidget);
  });

  testWidgets('quota reached (429): explains and offers the manual note', (
    t,
  ) async {
    final h = await openCredit(t);
    h.voice.uploadErrors.add(const ApiError('QUOTA_EXCEEDED', status: 429));
    await record(t);
    await t.tap(find.text('Arrêter l’enregistrement'));
    await t.pumpAndSettle();
    expect(
      find.text('Quota vocal atteint ce mois-ci. Écrivez la note.'),
      findsOneWidget,
    );
    expect(find.text('Écrire la note'), findsOneWidget);
  });

  testWidgets('empty transcript: retry then review', (t) async {
    final h = await openCredit(t);
    h.voice.polls = [
      const VoiceNote(
        id: 'v1',
        state: 'FAILED',
        version: 0,
        errorCode: 'EMPTY_TRANSCRIPT',
      ),
    ];
    h.voice.afterRetry = [
      const VoiceNote(
        id: 'v1',
        state: 'TRANSCRIBED',
        version: 1,
        transcript: 'litre hlib',
      ),
    ];
    await record(t);
    await t.tap(find.text('Arrêter l’enregistrement'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(
      find.text('Rien n’a été compris. Réessayez ou écrivez la note.'),
      findsOneWidget,
    );
    await t.tap(find.text('Réessayer'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(h.voice.retries, ['v1']);
    expect(find.text('litre hlib'), findsOneWidget);
  });

  testWidgets('UI 22 plays the linked voice note', (t) async {
    final h = Harness(customers: seed);
    h.ledger.entries.add(
      LedgerEntry(
        id: 'e9',
        customerId: 'a',
        type: EntryType.credit,
        amount: Money.parse('20'),
        occurredAt: DateTime.utc(2026, 12, 11),
        note: 'zouz kilo tmatem',
        voiceId: 'v1',
      ),
    );
    await h.pump(t, size: const Size(390, 1200), at: '/customers/a/entries/e9');
    await t.tap(find.text('Écouter le vocal'));
    await t.pumpAndSettle();
    expect(h.player.played, hasLength(1));
  });
}
