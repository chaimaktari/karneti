import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/domain/models.dart';
import '../../../core/l10n/gen/app_localizations.dart';
import '../../../core/money/money.dart';
import '../../../core/sync/offline.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/components.dart';
import '../data/voice_repository.dart';
import 'note_review_screen.dart';

/// What the credit screen receives: the reviewed note and the voice note to link.
class VoiceResult {
  const VoiceResult(this.text, this.voiceId);
  final String text;
  final String voiceId;
}

/// Button placed under the note field of UI 13.
Widget voiceNoteButton(
  Customer customer,
  Money? amount,
  void Function(String text, String? voiceId) onNote,
) => Builder(
  builder: (context) => OutlinedButton.icon(
    icon: const Icon(Icons.mic_none),
    label: Text(AppLocalizations.of(context).recordVoice),
    onPressed: () async {
      final r = await Navigator.of(context).push<VoiceResult>(
        MaterialPageRoute(
          builder: (_) => VoiceRecordScreen(customer: customer, amount: amount),
        ),
      );
      if (r != null) onNote(r.text, r.voiceId);
    },
  ),
);

/// "Écouter / Réécouter le vocal" (UI 22, UI 37); audio fetched with the session, never cached.
class VoicePlayButton extends ConsumerWidget {
  const VoicePlayButton({
    super.key,
    required this.voiceId,
    this.replay = false,
  });

  final String voiceId;
  final bool replay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return OutlinedButton.icon(
      icon: const Icon(Icons.play_arrow),
      label: Text(replay ? l.replayVoice : l.listenVoice),
      onPressed: () async {
        try {
          final bytes = await ref.read(voiceRepositoryProvider).audio(voiceId);
          await ref.read(voicePlayerProvider).play(bytes);
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(ApiError.from(e).message(l))),
            );
          }
        }
      },
    );
  }
}

enum _Phase { idle, recording, sending, pending, transcribing, failed, blocked }

/// UI 36 (record) and UI 41 (kept locally, transcription pending). The amount is never touched.
class VoiceRecordScreen extends ConsumerStatefulWidget {
  const VoiceRecordScreen({
    super.key,
    required this.customer,
    this.amount,
    this.pollEvery = const Duration(milliseconds: 1500),
    this.maxDuration = const Duration(seconds: 60),
  });

  final Customer customer;
  final Money? amount;
  final Duration pollEvery;
  final Duration maxDuration;

  @override
  ConsumerState<VoiceRecordScreen> createState() => _VoiceRecordScreenState();
}

class _VoiceRecordScreenState extends ConsumerState<VoiceRecordScreen> {
  _Phase _phase = _Phase.idle;
  String? _message;
  Duration _elapsed = Duration.zero;
  Timer? _ticker;
  Uint8List? _wav;
  Duration _length = Duration.zero;
  VoiceNote? _note;

  /// One id per recording: re-sending after a network error never creates a second note.
  String _clientVoiceId = const Uuid().v4();

  /// Kept so dispose() can release the microphone without touching ref.
  late final VoiceRecorder _recorder;

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(voiceRecorderProvider);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    if (_phase == _Phase.recording) _recorder.cancel();
    super.dispose();
  }

  Future<bool> _consent() async {
    if (ref.read(voiceConsentProvider)) return true;
    final l = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l.voiceConsentTitle,
      message: l.voiceConsentText,
      confirmLabel: l.accept,
    );
    if (ok) ref.read(voiceConsentProvider.notifier).give();
    return ok;
  }

  Future<void> _start() async {
    final l = AppLocalizations.of(context);
    if (!await _consent()) return;
    try {
      await _recorder.start();
    } on MicrophoneDenied {
      setState(() {
        _phase = _Phase.blocked;
        _message = l.micDenied;
      });
      return;
    } on RecordingUnsupported {
      setState(() {
        _phase = _Phase.blocked;
        _message = l.recordingUnsupported;
      });
      return;
    }
    _clientVoiceId = const Uuid().v4();
    setState(() {
      _phase = _Phase.recording;
      _elapsed = Duration.zero;
      _message = null;
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _elapsed += const Duration(seconds: 1));
      if (_elapsed >= widget.maxDuration) _stop();
    });
  }

  Future<void> _stop() async {
    if (_phase != _Phase.recording) return; // tap and 60 s auto-stop can race
    _phase = _Phase.sending;
    _ticker?.cancel();
    _length = _elapsed;
    _wav = await _recorder.stop();
    await _send();
  }

  Future<void> _cancel() async {
    _ticker?.cancel();
    if (_phase == _Phase.recording) {
      _phase = _Phase.idle;
      await _recorder.cancel();
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _send() async {
    final l = AppLocalizations.of(context);
    setState(() => _phase = _Phase.sending);
    try {
      _note = await ref
          .read(voiceRepositoryProvider)
          .upload(
            _clientVoiceId,
            _wav!,
            _length < const Duration(seconds: 1)
                ? const Duration(seconds: 1)
                : _length,
            consent: true,
          );
      await ref.read(offlineStoreProvider)?.dropVoice(_clientVoiceId);
    } catch (e) {
      final err = ApiError.from(e);
      if (!mounted) return;
      setState(() {
        if (err.code == ApiError.network) {
          _phase = _Phase.pending; // UI 41
          ref
              .read(offlineStoreProvider)
              ?.queueVoice(_clientVoiceId, widget.customer.id, _wav!, _length);
        } else {
          _phase = _Phase.blocked;
          _message = switch (err.code) {
            'QUOTA_EXCEEDED' => l.voiceQuota,
            'VOICE_UNAVAILABLE' => l.voiceUnavailable,
            _ => err.message(l),
          };
        }
      });
      return;
    }
    await _waitForTranscript();
  }

  Future<void> _waitForTranscript() async {
    final l = AppLocalizations.of(context);
    setState(() => _phase = _Phase.transcribing);
    final repo = ref.read(voiceRepositoryProvider);
    for (var i = 0; i < 60 && mounted; i++) {
      final note = _note!;
      if (note.ready) return _review(note);
      if (note.failed) {
        setState(() {
          _phase = _Phase.failed;
          _message = switch (note.errorCode) {
            'EMPTY_TRANSCRIPT' => l.voiceEmpty,
            'PROVIDER_PAYMENT_REQUIRED' => l.voiceUnavailable,
            _ => l.voiceFailed,
          };
        });
        return;
      }
      await Future<void>.delayed(widget.pollEvery);
      try {
        _note = await repo.get(note.id);
      } catch (_) {
        // Network hiccup while waiting: the server keeps working, keep polling.
      }
    }
    if (mounted) setState(() => _phase = _Phase.pending);
  }

  Future<void> _retryTranscription() async {
    try {
      _note = await ref.read(voiceRepositoryProvider).retry(_note!.id);
      await _waitForTranscript();
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _message = ApiError.from(e).message(AppLocalizations.of(context)),
        );
      }
    }
  }

  Future<void> _review(VoiceNote note) async {
    final reviewed = await Navigator.of(context).push<NoteReview>(
      MaterialPageRoute(
        builder: (_) => NoteReviewScreen(
          customer: widget.customer,
          amount: widget.amount,
          text: note.transcript ?? '',
          replay: VoicePlayButton(voiceId: note.id, replay: true),
        ),
      ),
    );
    if (!mounted) return;
    if (reviewed == null) {
      setState(() => _phase = _Phase.idle);
      return;
    }
    try {
      await ref
          .read(voiceRepositoryProvider)
          .review(note, reviewed.text, reviewed.items);
    } catch (_) {
      // The reviewed note still goes into the credit; item review can be redone later.
    }
    if (mounted) Navigator.of(context).pop(VoiceResult(reviewed.text, note.id));
  }

  String _clock(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final header = widget.amount == null
        ? widget.customer.name
        : '${widget.customer.name} • ${l.addCredit} ${widget.amount!.format()} ${l.currency}';
    return Scaffold(
      appBar: AppBar(title: Text(l.voiceNoteTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(header, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Text(
            l.speakNaturally,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(l.inTunisianDialect, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    _phase == _Phase.recording ? Icons.graphic_eq : Icons.mic,
                    size: 56,
                    color: KColors.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _clock(_phase == _Phase.recording ? _elapsed : _length),
                    semanticsLabel: _clock(_elapsed),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          StatusNotice(kind: NoticeKind.info, message: l.voiceWillBeText),
          const SizedBox(height: 16),
          ..._actions(l),
          const SizedBox(height: 12),
          Text(l.amountUnchanged, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  List<Widget> _actions(AppLocalizations l) {
    Widget cancel([String? label]) =>
        OutlinedButton(onPressed: _cancel, child: Text(label ?? l.cancel));
    Widget busy(String text) => Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 8),
        Text(text),
      ],
    );
    return switch (_phase) {
      _Phase.idle => [
        FilledButton.icon(
          icon: const Icon(Icons.mic),
          label: Text(l.startRecording),
          onPressed: _start,
        ),
        const SizedBox(height: 8),
        cancel(),
      ],
      _Phase.recording => [
        FilledButton.icon(
          icon: const Icon(Icons.stop),
          label: Text(l.stopRecording),
          onPressed: _stop,
        ),
        const SizedBox(height: 8),
        cancel(),
      ],
      _Phase.sending => [busy(l.sendingVoice)],
      _Phase.transcribing => [busy(l.transcribing)],
      _Phase.pending => [
        StatusNotice(
          kind: NoticeKind.warning,
          message: '${l.pendingTitle}\n${l.pendingText}',
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _note == null ? _send : _waitForTranscript,
          child: Text(l.retrySend),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          // The recording stays queued on the device and is linked to this credit later.
          onPressed: () =>
              ref.read(offlineStoreProvider) == null || _note != null
              ? _cancel()
              : Navigator.of(context)
                    .pop(VoiceResult('', '$pendingVoicePrefix$_clientVoiceId')),
          child: Text(l.continueWithout),
        ),
      ],
      _Phase.failed => [
        StatusNotice(kind: NoticeKind.danger, message: _message ?? ''),
        const SizedBox(height: 12),
        FilledButton(onPressed: _retryTranscription, child: Text(l.retry)),
        const SizedBox(height: 8),
        cancel(l.writeNote),
      ],
      _Phase.blocked => [
        StatusNotice(kind: NoticeKind.warning, message: _message ?? ''),
        const SizedBox(height: 12),
        cancel(l.writeNote),
      ],
    };
  }
}
