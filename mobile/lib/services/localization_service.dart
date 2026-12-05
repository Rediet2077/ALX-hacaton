import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:adera_mobile/models/language.dart';

/// Loads the translation files and looks up text. English is always loaded and is the fallback
/// for any key a language does not have yet, so a missing translation never shows a blank or a key.
class LocalizationService {
  LocalizationService({Future<String> Function(String path)? loader}) : _load = loader ?? rootBundle.loadString;
  final Future<String> Function(String path) _load;
  Map<String, String> _en = {};
  Map<String, String> _current = {};
  String code = kDefaultLanguage;

  Future<Map<String, String>> _read(String c) async {
    final raw = jsonDecode(await _load('assets/lang/$c.json')) as Map<String, dynamic>;
    return {for (final e in raw.entries) if (!e.key.startsWith('_')) e.key: e.value as String};
  }

  Future<void> load(String c) async {
    if (_en.isEmpty) {
      try {
        _en = await _read(kDefaultLanguage);
      } catch (e) {
        // ignore: avoid_print
        print('english file failed: $e');
      }
    }
    try {
      _current = c == kDefaultLanguage ? _en : await _read(c);
      code = c;
    } catch (_) {
      _current = _en;
      code = kDefaultLanguage;
    }
  }

  /// Text for [key] in the current language, falling back to English, then to a neutral dash (never the key).
  String t(String key, [Map<String, String>? args]) {
    var s = _current[key] ?? _en[key] ?? '…';
    args?.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  bool has(String key) => _current.containsKey(key);
}
