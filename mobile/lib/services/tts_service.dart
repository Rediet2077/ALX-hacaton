import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';

/// The phone's own text-to-speech voices. A port, so tests can use a fake.
/// Nothing is sent anywhere: the phone (or browser) speaks the text itself.
abstract class TtsPort {
  /// Language tags this phone can speak, like "en-US" or "sw-KE". May be empty if the phone does not say.
  Future<List<String>> languages();
  Future<void> setLanguage(String tag);
  /// [speed] is 0.75 (slower), 1.0 (normal) or 1.25 (faster). The port maps it to what the platform expects.
  Future<void> setSpeed(double speed);
  Future<void> speak(String text);
  Future<void> stop();
  /// Fires when speaking ends by itself, is stopped, or fails.
  Stream<void> get finished;
}

class DeviceTts implements TtsPort {
  DeviceTts() {
    _tts.setCompletionHandler(() => _done.add(null));
    _tts.setCancelHandler(() => _done.add(null));
    _tts.setErrorHandler((_) => _done.add(null));
  }

  final FlutterTts _tts = FlutterTts();
  final _done = StreamController<void>.broadcast();

  @override
  Future<List<String>> languages() async {
    try {
      final l = await _tts.getLanguages;
      return l is List ? [for (final x in l) if (x != null) '$x'] : const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> setLanguage(String tag) async => _tts.setLanguage(tag);

  // Browsers treat 1.0 as normal; Android and iOS treat 0.5 as normal.
  @override
  Future<void> setSpeed(double speed) async => _tts.setSpeechRate(kIsWeb ? speed : 0.5 * speed);

  @override
  Future<void> speak(String text) async => _tts.speak(text);

  @override
  Future<void> stop() async => _tts.stop();

  @override
  Stream<void> get finished => _done.stream;
}
