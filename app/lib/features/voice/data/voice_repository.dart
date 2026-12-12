import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import '../../../core/network/api_error.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import 'extraction_repository.dart';

/// Server states: UPLOADED (queued), TRANSCRIBING, TRANSCRIBED (ready), FAILED, QUOTA_EXCEEDED.
class VoiceNote {
  const VoiceNote({
    required this.id,
    required this.state,
    required this.version,
    this.errorCode,
    this.transcript,
    this.items = const [],
  });

  final String id;
  final String state;
  final int version;
  final String? errorCode;
  final String? transcript;
  final List<DetectedItem> items;

  bool get ready => state == 'TRANSCRIBED';
  bool get failed => state == 'FAILED' || state == 'QUOTA_EXCEEDED';

  factory VoiceNote.fromJson(Map<String, dynamic> j) => VoiceNote(
    id: j['id'] as String,
    state: j['state'] as String,
    version: (j['version'] as num).toInt(),
    errorCode: j['errorCode'] as String?,
    transcript: j['transcript'] as String?,
  );
}

abstract class VoiceRepository {
  /// [clientVoiceId] makes a re-send after a network error idempotent.
  Future<VoiceNote> upload(
    String clientVoiceId,
    Uint8List wav,
    Duration duration, {
    required bool consent,
  });

  Future<VoiceNote> get(String id);

  Future<VoiceNote> retry(String id);

  Future<void> review(
    VoiceNote note,
    String editedNote,
    List<DetectedItem> items,
  );

  Future<Uint8List> audio(String id);
}

class HttpVoiceRepository implements VoiceRepository {
  HttpVoiceRepository(this.dio);
  final Dio dio;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<VoiceNote> upload(
    String clientVoiceId,
    Uint8List wav,
    Duration duration, {
    required bool consent,
  }) => _call(() async {
    final r = await dio.post(
      '/voice-notes',
      data: FormData.fromMap({
        'audio': MultipartFile.fromBytes(
          wav,
          filename: 'note.wav',
          contentType: DioMediaType('audio', 'wav'),
        ),
        'clientVoiceId': clientVoiceId,
        'consent': '$consent',
        'durationMs': '${duration.inMilliseconds}',
      }),
    );
    return VoiceNote.fromJson(r.data as Map<String, dynamic>);
  });

  @override
  Future<VoiceNote> get(String id) => _call(() async {
    final r = await dio.get('/voice-notes/$id');
    return VoiceNote.fromJson(r.data as Map<String, dynamic>);
  });

  @override
  Future<VoiceNote> retry(String id) => _call(() async {
    final r = await dio.post('/voice-notes/$id/retry');
    return VoiceNote.fromJson(r.data as Map<String, dynamic>);
  });

  @override
  Future<void> review(
    VoiceNote note,
    String editedNote,
    List<DetectedItem> items,
  ) => _call(() async {
    await dio.patch(
      '/voice-notes/${note.id}/review',
      data: {
        'version': note.version,
        'editedNote': editedNote,
        'items': [for (final i in items) i.toJson()],
      },
    );
  });

  @override
  Future<Uint8List> audio(String id) => _call(() async {
    final r = await dio.get<List<int>>(
      '/voice-notes/$id/audio',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data!);
  });
}

final voiceRepositoryProvider = Provider<VoiceRepository>(
  (ref) => HttpVoiceRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);

class RecordingUnsupported implements Exception {}

class MicrophoneDenied implements Exception {}

/// Microphone access, kept behind an interface (fake in tests, real plugin in the app).
abstract class VoiceRecorder {
  /// Asks for the microphone only now (just in time). Throws [MicrophoneDenied]
  /// or [RecordingUnsupported].
  Future<void> start();

  /// Stops and returns a WAV file (16 kHz mono PCM).
  Future<Uint8List> stop();

  Future<void> cancel();
}

/// PCM stream on every platform the plugin supports, wrapped in a WAV header here, so the
/// same bytes work on Android, iOS, macOS, Windows, Linux and Web without file paths.
class PluginVoiceRecorder implements VoiceRecorder {
  static const sampleRate = 16000;
  AudioRecorder? _rec;
  StreamSubscription<Uint8List>? _sub;
  final _pcm = BytesBuilder(copy: false);

  @override
  Future<void> start() async {
    final rec = _rec = AudioRecorder();
    if (!await rec.hasPermission()) throw MicrophoneDenied();
    try {
      if (!await rec.isEncoderSupported(AudioEncoder.pcm16bits)) {
        throw RecordingUnsupported();
      }
      _pcm.clear();
      final stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: 1,
        ),
      );
      _sub = stream.listen(_pcm.add);
    } on RecordingUnsupported {
      rethrow;
    } catch (_) {
      throw RecordingUnsupported();
    }
  }

  @override
  Future<Uint8List> stop() async {
    await _rec?.stop();
    await _sub?.cancel();
    await _rec?.dispose();
    _rec = null;
    return wavFromPcm16(_pcm.takeBytes(), sampleRate);
  }

  @override
  Future<void> cancel() async {
    await _sub?.cancel();
    await _rec?.cancel();
    await _rec?.dispose();
    _rec = null;
    _pcm.clear();
  }
}

/// 44-byte RIFF header + little-endian 16-bit mono samples.
Uint8List wavFromPcm16(Uint8List pcm, int sampleRate) {
  final h = ByteData(44);
  void ascii(int at, String s) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  h.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little); // PCM
  h.setUint16(22, 1, Endian.little); // mono
  h.setUint32(24, sampleRate, Endian.little);
  h.setUint32(28, sampleRate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  h.setUint32(40, pcm.length, Endian.little);
  return (BytesBuilder()
        ..add(h.buffer.asUint8List())
        ..add(pcm))
      .takeBytes();
}

final voiceRecorderProvider = Provider<VoiceRecorder>(
  (ref) => PluginVoiceRecorder(),
);

abstract class VoicePlayer {
  Future<void> play(Uint8List wav);
  Future<void> stop();
}

class PluginVoicePlayer implements VoicePlayer {
  final _player = AudioPlayer();

  @override
  Future<void> play(Uint8List wav) =>
      _player.play(BytesSource(wav, mimeType: 'audio/wav'));

  @override
  Future<void> stop() => _player.stop();
}

final voicePlayerProvider = Provider<VoicePlayer>((ref) {
  final p = PluginVoicePlayer();
  ref.onDispose(p.stop);
  return p;
});

/// Consent given in this app session (asked before the first upload).
final voiceConsentProvider = NotifierProvider<VoiceConsent, bool>(
  VoiceConsent.new,
);

class VoiceConsent extends Notifier<bool> {
  @override
  bool build() => false;

  void give() => state = true;
}
