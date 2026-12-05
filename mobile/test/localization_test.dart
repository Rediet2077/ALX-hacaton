import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:adera_mobile/models/language.dart';
import 'package:adera_mobile/services/localization_service.dart';

Map<String, String> read(String code) {
  final raw = jsonDecode(File('assets/lang/$code.json').readAsStringSync()) as Map<String, dynamic>;
  return {for (final e in raw.entries) if (!e.key.startsWith('_')) e.key: e.value as String};
}

Set<String> holes(String s) => RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  final en = read('en');

  test('all five languages and English exist as separate files', () {
    expect(kLanguages.map((l) => l.code), ['en', 'am', 'om', 'ti', 'so', 'sw']);
    for (final l in kLanguages) {
      expect(File('assets/lang/${l.code}.json').existsSync(), isTrue, reason: l.code);
    }
  });

  test('no language has a key English does not have, and placeholders match', () {
    for (final l in kLanguages.skip(1)) {
      final t = read(l.code);
      for (final e in t.entries) {
        expect(en.containsKey(e.key), isTrue, reason: '${l.code} has unknown key ${e.key}');
        expect(holes(e.value), holes(en[e.key]!), reason: '${l.code}/${e.key}');
        expect(e.value.trim(), isNotEmpty, reason: '${l.code}/${e.key}');
      }
    }
  });

  test('every language covers the safety, navigation and new voice features', () {
    const must = ['safety.urgent', 'safety.privacy_first', 'shell.home', 'shell.get_help', 'story.title', 'rec.start', 'rec.denied', 'rec.failed', 'rec.saved', 'vault.audio', 'vault.integrity_note', 'lang.title'];
    for (final l in kLanguages.skip(1)) {
      final t = read(l.code);
      for (final k in must) {
        expect(t.containsKey(k), isTrue, reason: '${l.code} lacks $k');
        expect(t[k], isNot(en[k]), reason: '${l.code}/$k is still English');
      }
    }
  });

  test('translated files say they are drafts until a native speaker reviews them', () {
    for (final l in kLanguages.skip(1)) {
      final meta = (jsonDecode(File('assets/lang/${l.code}.json').readAsStringSync()) as Map)['_meta'] as Map;
      expect(meta['reviewed'], isFalse, reason: l.code);
      expect(l.reviewed, isFalse);
    }
  });

  test('Ethiopic languages use Ethiopic script and Latin languages do not', () {
    bool hasEthiopic(String s) => s.runes.any((r) => r >= 0x1200 && r <= 0x137F);
    for (final l in kLanguages) {
      final t = read(l.code);
      if (l.code == 'en') continue;
      expect(hasEthiopic(t['shell.home']!), l.ethiopic, reason: l.code);
    }
  });

  test('a missing key falls back to English and never shows the key', () async {
    final svc = LocalizationService(loader: (p) async => File(p).readAsStringSync());
    await svc.load('am');
    expect(svc.t('shell.home'), read('am')['shell.home']);
    final missing = en.keys.firstWhere((k) => !read('am').containsKey(k));
    expect(svc.t(missing), en[missing]);
    expect(svc.t('does.not.exist'), '…');
    expect(svc.t('vault.shared', {'n': '2'}), contains('2'));
  });

  test('an unknown language falls back to English', () async {
    final svc = LocalizationService(loader: (p) async => File(p).readAsStringSync());
    await svc.load('xx');
    expect(svc.code, 'en');
  });
}
