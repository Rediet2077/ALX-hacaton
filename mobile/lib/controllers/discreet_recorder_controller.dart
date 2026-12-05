import 'package:flutter/foundation.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';

/// Stores a finished clip on this phone (the encrypted outbox). Never uploads.
typedef KeepOnPhone = Future<void> Function(Uint8List bytes, String mime, int durationMs, DateTime recordedAt);

/// The discreet recorder: a plain-looking screen that records only after she taps Start, shows that it is
/// recording the whole time, and keeps every clip on this phone, encrypted, until she chooses to send it.
///
/// Rules:
/// - It never starts by itself and never records without the visible indicator.
/// - Stopping keeps the clip on the phone. Nothing is uploaded from here.
/// - Leaving the screen while recording (back, quick exit, auto-lock) stops and keeps what was recorded,
///   so a hurried exit does not lose it.
class DiscreetRecorderController extends ChangeNotifier {
  DiscreetRecorderController({required this.rec, required this.keep}) {
    rec.addListener(notifyListeners);
  }

  final RecordingController rec;
  final KeepOnPhone keep;

  /// How many clips were kept on the phone during this visit.
  int keptCount = 0;
  bool _closed = false;

  bool get active => rec.state == RecState.recording || rec.state == RecState.paused || rec.state == RecState.interrupted;
  RecState get state => rec.state;
  int get elapsedMs => rec.elapsedMs;
  String? get errorKey => rec.errorKey;

  Future<void> start() async {
    if (_closed || active) return;
    if (rec.state == RecState.savedLocally || rec.state == RecState.failed) {
      await rec.discard(); // back to idle for the next clip; the last one is already on the phone
    }
    await rec.start();
  }

  Future<void> pause() => rec.pause();
  Future<void> resume() => rec.resume();

  /// Stop and keep on this phone. Returns true when the clip is safely stored.
  Future<bool> stopAndKeep() async {
    if (!active) return false;
    await rec.stop();
    if (!rec.hasClip) return false; // nothing was captured (no microphone); the error is shown
    await rec.saveLocally(keep);
    final ok = rec.state == RecState.savedLocally;
    if (ok) keptCount++;
    notifyListeners();
    return ok;
  }

  /// Called when the screen goes away. A recording in progress is stopped and kept, then everything is released.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      if (active) await stopAndKeep();
    } finally {
      rec.removeListener(notifyListeners);
      rec.dispose();
    }
  }
}
