import 'dart:async';
import 'dart:typed_data';
import 'package:adera_mobile/services/audio_recording_service.dart';

/// A microphone that records nothing real. Tests drive it by hand.
class FakeRecorder implements RecorderPort {
  FakeRecorder({this.permission = true, this.failStart = false});
  bool permission;
  bool failStart;
  bool started = false, paused = false, cancelled = false, disposed = false;
  final _levels = StreamController<double>.broadcast();
  final _interrupts = StreamController<void>.broadcast();

  void emitLevel(double v) => _levels.add(v);
  void interrupt() => _interrupts.add(null);

  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<void> start() async {
    if (failStart) throw StateError('no mic');
    started = true;
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = false;
  @override
  Future<RecordedClip?> stop() async => RecordedClip(Uint8List.fromList(List.generate(2000, (i) => i % 251)), 'audio/webm');
  @override
  Future<void> cancel() async => cancelled = true;
  @override
  Stream<double> get levels => _levels.stream;
  @override
  Stream<void> get interruptions => _interrupts.stream;
  @override
  Future<void> dispose() async => disposed = true;
}

class FakePlayer implements PlayerPort {
  int plays = 0;
  bool paused = false, disposed = false;
  final _done = StreamController<void>.broadcast();
  void finish() => _done.add(null);
  @override
  Future<void> playBytes(Uint8List bytes, String mime) async => plays++;
  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> stop() async {}
  @override
  Stream<void> get onComplete => _done.stream;
  @override
  Future<void> dispose() async => disposed = true;
}
