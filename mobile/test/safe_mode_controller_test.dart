import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';

Future<SafeModeController> fresh([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  final c = SafeModeController(prefs: await SharedPreferences.getInstance());
  await c.init();
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults protect her: auto-lock on, private notifications, hidden preview, no PIN', () async {
    final c = await fresh();
    expect(c.enabled, isFalse);
    expect(c.autoLockMinutes, 5);
    expect(c.hideNotifications, isTrue);
    expect(c.hideInAppSwitcher, isTrue);
    expect(c.hasPin, isFalse);
    expect(c.requirePin, isFalse);
  });

  test('auto-lock: away longer than the setting locks, shorter does not, off never does', () async {
    final c = await fresh();
    final t0 = DateTime(2026, 1, 1, 10);
    c.wentToBackground(t0);
    expect(c.shouldLockOnReturn(t0.add(const Duration(minutes: 4))), isFalse);
    c.wentToBackground(t0);
    expect(c.shouldLockOnReturn(t0.add(const Duration(minutes: 5))), isTrue);
    await c.update(autoLockMinutes: 0);
    c.wentToBackground(t0);
    expect(c.shouldLockOnReturn(t0.add(const Duration(hours: 5))), isFalse);
  });

  test('the PIN is stored only as a salted hash and checked correctly', () async {
    final c = await fresh();
    await c.setPin('2468');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('safe.pin_hash'), isNot(contains('2468')));
    expect(prefs.getString('safe.pin_salt'), isNotNull);
    expect(c.requirePin, isTrue);
    expect(c.checkPin('2468'), isTrue);
    expect(c.checkPin('1357'), isFalse);
    // A second controller reading the same phone storage accepts the same PIN.
    final again = SafeModeController(prefs: prefs);
    await again.init();
    expect(again.checkPin('2468'), isTrue);
  });

  test('five wrong PINs lock even the right PIN for a while', () async {
    final c = await fresh();
    await c.setPin('2468');
    for (var i = 0; i < SafeModeController.maxPinTries; i++) {
      expect(c.checkPin('0000'), isFalse);
    }
    expect(c.pinLocked, isTrue);
    expect(c.checkPin('2468'), isFalse);
  });

  test('bad settings are refused and nothing is saved', () async {
    final c = await fresh();
    expect(() => c.update(autoLockMinutes: 7), throwsArgumentError);
    expect(() => c.update(requirePin: true), throwsStateError);
    expect(SafeModeController.validPin('12'), isFalse);
    expect(SafeModeController.validPin('12a4'), isFalse);
    expect(SafeModeController.validPin('123456'), isTrue);
    expect(c.autoLockMinutes, 5);
  });

  test('removing the PIN turns off the PIN requirement', () async {
    final c = await fresh();
    await c.setPin('2468');
    await c.clearPin();
    expect(c.hasPin, isFalse);
    expect(c.requirePin, isFalse);
    expect(c.checkPin('anything'), isTrue);
  });
}
