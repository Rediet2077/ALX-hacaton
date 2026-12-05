import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/audio_recording_service.dart';
import 'package:adera_mobile/services/evidence_integrity_service.dart';

enum RecState { idle, permissionDenied, recording, paused, interrupted, recorded, uploading, failed, saved, savedLocally }

/// Runs one recording from first tap to saved. It owns the timer, the waveform levels, the clip in memory
/// and the upload. It never keeps anything after the clip is saved or deleted.
class RecordingController extends ChangeNotifier {
  RecordingController({required this.recorder, required this.player, this.maxSeconds = 30 * 60});
  final RecorderPort recorder;
  final PlayerPort player;
  final int maxSeconds;

  RecState state = RecState.idle;
  RecordedClip? clip;
  bool playing = false;
  double progress = 0;
  String? errorKey; // translation key for the last problem
  Map<String, dynamic>? saved;
  DateTime? startedAt; // when she began recording: kept with the clip if it is sent later
  final List<double> levels = [];
  final Stopwatch _clock = Stopwatch();
  Timer? _tick;
  StreamSubscription<double>? _lv;
  StreamSubscription<void>? _int;
  StreamSubscription<void>? _done;

  int get elapsedMs => _clock.elapsedMilliseconds;
  bool get hasClip => clip != null;

  void _set(RecState s) {
    state = s;
    notifyListeners();
  }

  Future<void> start() async {
    errorKey = null;
    if (!await recorder.requestPermission()) {
      _set(RecState.permissionDenied);
      return;
    }
    try {
      await recorder.start();
    } catch (_) {
      errorKey = 'rec.no_mic_support';
      _set(RecState.idle);
      return;
    }
    levels.clear();
    startedAt = DateTime.now();
    _clock..reset()..start();
    _lv = recorder.levels.listen((v) {
      levels.add(v);
      if (levels.length > 48) levels.removeAt(0);
      notifyListeners();
    });
    _int = recorder.interruptions.listen((_) => _onInterrupted());
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_clock.elapsed.inSeconds >= maxSeconds) {
        stop();
      } else {
        notifyListeners();
      }
    });
    _set(RecState.recording);
  }

  /// The phone took the microphone away. What was recorded is kept; she may continue or save it.
  void _onInterrupted() {
    if (state != RecState.recording) return;
    _clock.stop();
    _set(RecState.interrupted);
  }

  Future<void> pause() async {
    if (state != RecState.recording) return;
    await recorder.pause();
    _clock.stop();
    _set(RecState.paused);
  }

  Future<void> resume() async {
    if (state != RecState.paused && state != RecState.interrupted) return;
    try {
      await recorder.resume();
    } catch (_) {
      await stop(); // the recorder cannot continue: keep what we have
      return;
    }
    _clock.start();
    _set(RecState.recording);
  }

  Future<void> stop() async {
    if (state != RecState.recording && state != RecState.paused && state != RecState.interrupted) return;
    _clock.stop();
    _tick?.cancel();
    await _lv?.cancel();
    await _int?.cancel();
    clip = await recorder.stop();
    if (clip == null || clip!.bytes.isEmpty) {
      clip = null;
      errorKey = 'rec.no_mic_support';
      _set(RecState.idle);
    } else {
      _set(RecState.recorded);
    }
  }

  Future<void> togglePlay() async {
    if (clip == null) return;
    if (playing) {
      await player.pause();
      playing = false;
    } else {
      _done ??= player.onComplete.listen((_) {
        playing = false;
        notifyListeners();
      });
      await player.playBytes(clip!.bytes, clip!.mime);
      playing = true;
    }
    notifyListeners();
  }

  /// Delete the recording on this phone and go back to the start. Nothing had been saved anywhere.
  Future<void> discard() async {
    await player.stop();
    playing = false;
    clip = null;
    _clock.reset();
    levels.clear();
    errorKey = null;
    progress = 0;
    _set(RecState.idle);
  }

  /// Send it. [upload] does the actual call so the same controller serves stories and evidence.
  /// Only a real success from the server ends in [RecState.saved].
  Future<void> save(Future<Map<String, dynamic>> Function(Uint8List bytes, String mime, int durationMs, String sha256, void Function(double) onProgress) upload) async {
    final c = clip;
    if (c == null || state == RecState.uploading) return;
    errorKey = null;
    progress = 0;
    _set(RecState.uploading);
    try {
      final r = await upload(c.bytes, c.mime, elapsedMs, EvidenceIntegrityService.sha256Hex(c.bytes), (p) {
        progress = p;
        notifyListeners();
      });
      saved = r;
      clip = null; // the only copy now lives on the server; nothing stays here
      _set(RecState.saved);
    } on ApiError catch (e) {
      errorKey = e.status == 0 || e.status >= 500 ? 'rec.failed' : 'rec.rejected';
      _set(RecState.failed);
    } catch (_) {
      errorKey = 'rec.failed';
      _set(RecState.failed);
    }
  }

  /// Keep it on this phone, encrypted, to send later. Works with no connection and without signing in.
  /// [keep] stores it (the offline outbox) and gets the clip, its length and the time recording started.
  Future<void> saveLocally(Future<void> Function(Uint8List bytes, String mime, int durationMs, DateTime recordedAt) keep) async {
    final c = clip;
    if (c == null || state == RecState.uploading) return;
    errorKey = null;
    try {
      await keep(c.bytes, c.mime, elapsedMs, startedAt ?? DateTime.now());
      clip = null; // the outbox holds the encrypted copy now
      _set(RecState.savedLocally);
    } catch (_) {
      errorKey = 'sync.err.no_space';
      _set(RecState.failed);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lv?.cancel();
    _int?.cancel();
    _done?.cancel();
    if (state == RecState.recording || state == RecState.paused || state == RecState.interrupted) recorder.cancel();
    clip = null; // never leave audio behind
    recorder.dispose();
    player.dispose();
    super.dispose();
  }
}
