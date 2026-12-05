import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/models/language.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dates, numbers, sizes and durations format in every language without throwing', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = LanguageController(prefs: prefs);
    await c.init();
    for (final l in kLanguages) {
      await c.select(l.code);
      expect(c.code, l.code);
      expect(c.date(DateTime.utc(2026, 12, 5, 9, 30)), isNotEmpty, reason: l.code);
      expect(c.number(12345), isNotEmpty, reason: l.code);
      expect(c.size(3 * 1048576), contains('MB'), reason: l.code);
      expect(c.duration(65000), '01:05', reason: l.code);
    }
  });

  test('the chosen language is saved on the phone and restored next launch', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = LanguageController(prefs: prefs);
    await a.init();
    expect(a.chosenBefore, isFalse);
    await a.select('ti');
    final b = LanguageController(prefs: prefs);
    await b.init();
    expect(b.code, 'ti');
    expect(b.chosenBefore, isTrue);
    expect(b.t('shell.home'), isNot('Home'));
  });
}
