import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// What a finished recording looks like to the rest of the app: bytes in memory and nothing on disk.
class RecordedClip {
  RecordedClip(this.bytes, this.mime);
  final Uint8List bytes;
  final String mime;
}

/// The microphone. A port, so tests can use a fake and the app can use the real one.
abstract class RecorderPort {
  Future<bool> requestPermission();
  Future<void> start();
  Future<void> pause();
  Future<void> resume();
  Future<RecordedClip?> stop();
  Future<void> cancel();
  /// Sound level 0..1, for the waveform.
  Stream<double> get levels;
  /// Fires when the system stops or pauses the recording by itself (a call, another app, a lost device).
  Stream<void> get interruptions;
  Future<void> dispose();
}

/// What plays a recording. A port too.
abstract class PlayerPort {
  Future<void> playBytes(Uint8List bytes, String mime);
  Future<void> pause();
  Future<void> stop();
  Stream<void> get onComplete;
  Future<void> dispose();
}

/// Real microphone using the `record` package. The audio is held in memory only; any temp file is deleted at once.
class DeviceRecorder implements RecorderPort {
  final AudioRecorder _rec = AudioRecorder();
  String? _path;
  bool _expecting = false;
  final _interrupt = StreamController<void>.broadcast();
  StreamSubscription<RecordState>? _sub;

  DeviceRecorder() {
    _sub = _rec.onStateChanged().listen((s) {
      if (!_expecting && (s == RecordState.pause || s == RecordState.stop)) _interrupt.add(null);
    });
  }

  static String get mime => kIsWeb ? 'audio/webm' : 'audio/mp4';

  Future<T> _own<T>(Future<T> Function() f) async {
    _expecting = true;
    try {
      return await f();
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      _expecting = false;
    }
  }

  @override
  Future<bool> requestPermission() => _rec.hasPermission();

  @override
  Future<void> start() => _own(() async {
        var path = '';
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          path = '${dir.path}/note_${DateTime.now().microsecondsSinceEpoch}.m4a';
        }
        _path = path;
        await _rec.start(
          RecordConfig(encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc, numChannels: 1, bitRate: 64000),
          path: path,
        );
      });

  @override
  Future<void> pause() => _own(_rec.pause);
  @override
  Future<void> resume() => _own(_rec.resume);

  @override
  Future<RecordedClip?> stop() => _own(() async {
        final p = await _rec.stop();
        if (p == null) return null;
        try {
          final bytes = kIsWeb ? await http.readBytes(Uri.parse(p)) : await File(p).readAsBytes();
          return RecordedClip(bytes, mime);
        } finally {
          await _deleteTemp(p);
        }
      });

  Future<void> _deleteTemp(String? p) async {
    if (kIsWeb || p == null || p.isEmpty) return;
    try {
      final f = File(p);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  @override
  Future<void> cancel() => _own(() async {
        try {
          await _rec.cancel();
        } catch (_) {}
        await _deleteTemp(_path);
      });

  @override
  Stream<double> get levels =>
      _rec.onAmplitudeChanged(const Duration(milliseconds: 120)).map((a) => ((a.current + 60) / 60).clamp(0.05, 1.0).toDouble());

  @override
  Stream<void> get interruptions => _interrupt.stream;

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    await _interrupt.close();
    await _rec.dispose();
  }
}

class DevicePlayer implements PlayerPort {
  final AudioPlayer _p = AudioPlayer();
  @override
  Future<void> playBytes(Uint8List bytes, String mime) => _p.play(BytesSource(bytes, mimeType: mime));
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> stop() => _p.stop();
  @override
  Stream<void> get onComplete => _p.onPlayerComplete;
  @override
  Future<void> dispose() => _p.dispose();
}

/// Where the app gets its microphone and speaker. Tests replace these with fakes.
class MediaPorts {
  static RecorderPort Function() recorder = () => DeviceRecorder();
  static PlayerPort Function() player = () => DevicePlayer();
}
