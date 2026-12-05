import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/services/tts_service.dart';

enum ReadResult { speaking, stopped, noVoice, failed }

/// Reads screen text aloud with the phone's own voices, for people who prefer listening to reading.
///
/// Honesty rules: if the phone has no voice for her language, it says so and does not read the text in a
/// voice for another language (that would sound like nonsense). It never reads anything by itself:
/// only when she taps the speaker. Quick exit stops it at once.
class ReadAloudController extends ChangeNotifier {
  ReadAloudController({TtsPort? tts, SharedPreferences? prefs}) : _ttsOverride = tts, _prefs = prefs;

  static ReadAloudController instance = ReadAloudController();

  final TtsPort? _ttsOverride;
  TtsPort? _ttsLazy;
  TtsPort get _tts => _ttsOverride ?? (_ttsLazy ??= DeviceTts());
  SharedPreferences? _prefs;
  StreamSubscription<void>? _sub;

  static const speeds = [0.75, 1.0, 1.25];
  static const _speedKey = 'tts.speed';

  /// The region most likely to have a voice for each app language. Any voice for the language is accepted.
  static const preferredTag = {'en': 'en-US', 'am': 'am-ET', 'om': 'om-ET', 'ti': 'ti-ET', 'so': 'so-SO', 'sw': 'sw-KE'};

  double speed = 1.0;
  /// Which text is being read now (so only that speaker shows Stop). Null when silent.
  Object? speakingId;
  List<String>? _langs;

  bool get speaking => speakingId != null;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    final s = _prefs!.getDouble(_speedKey);
    if (s != null && speeds.contains(s)) speed = s;
    notifyListeners();
  }

  Future<void> setSpeed(double s) async {
    if (!speeds.contains(s)) return;
    speed = s;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setDouble(_speedKey, s);
    notifyListeners();
  }

  /// The voice tag to use for an app language, or null if this phone has none.
  Future<String?> voiceFor(String lang) async {
    if (_langs == null || _langs!.isEmpty) _langs = await _tts.languages(); // browsers load voices late
    final want = lang.toLowerCase();
    final pref = preferredTag[lang]?.toLowerCase();
    String norm(String t) => t.toLowerCase().replaceAll('_', '-');
    final all = _langs!.map(norm).toList();
    if (pref != null && all.contains(pref)) return preferredTag[lang];
    for (final t in _langs!) {
      final n = norm(t);
      if (n == want || n.startsWith('$want-')) return t;
    }
    return null;
  }

  Future<bool> hasVoice(String lang) async => await voiceFor(lang) != null;

  /// Read [text] in [lang]. Tapping again on the same [id] stops it.
  Future<ReadResult> toggle(Object id, String text, String lang) async {
    if (speakingId == id) {
      await stop();
      return ReadResult.stopped;
    }
    await stop();
    final tag = await voiceFor(lang);
    if (tag == null) return ReadResult.noVoice;
    try {
      _sub ??= _tts.finished.listen((_) {
        speakingId = null;
        notifyListeners();
      });
      await _tts.setLanguage(tag);
      await _tts.setSpeed(speed);
      speakingId = id;
      notifyListeners();
      await _tts.speak(text);
      return ReadResult.speaking;
    } catch (_) {
      speakingId = null;
      notifyListeners();
      return ReadResult.failed;
    }
  }

  Future<void> stop() async {
    final was = speakingId != null;
    speakingId = null;
    if (was) notifyListeners();
    try {
      await _tts.stop();
    } catch (_) {/* nothing was speaking */}
  }

  /// Stop only if [id] is the one speaking (a screen closing must not cut off another screen).
  Future<void> stopIf(Object id) async {
    if (speakingId == id) await stop();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
