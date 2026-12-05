import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/services/api.dart';

/// Safe Mode: the neutral shopping screen, quick exit, auto-lock and the PIN to come back.
///
/// What is kept on the phone: only these settings and a salted, slowed hash of the Safe Mode PIN.
/// Nothing about her case. The PIN never leaves the phone; the other settings are copied to her case when signed in.
/// Safe Mode never deletes evidence and never changes who can see what.
class SafeModeController extends ChangeNotifier {
  SafeModeController({SharedPreferences? prefs}) : _prefs = prefs;
  static SafeModeController instance = SafeModeController();

  static const lockChoices = [0, 1, 5, 15, 30];
  static const maxPinTries = 5;
  static const _channel = MethodChannel('adera/privacy');

  SharedPreferences? _prefs;
  bool loaded = false;

  bool enabled = false;            // open on the shopping screen
  int autoLockMinutes = 5;         // 0 = off
  bool hideNotifications = true;   // neutral wording only (ADERA sends no notifications yet)
  bool hideInAppSwitcher = true;   // blank preview in recent apps (Android)
  bool requirePin = false;         // PIN before leaving the shop
  String? _pinHash;
  String? _pinSalt;
  int _wrongTries = 0;
  DateTime? _lockedUntil;

  bool get hasPin => _pinHash != null;
  bool get pinLocked => _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  Future<void> init() async {
    if (loaded) return;
    try {
      _prefs ??= await SharedPreferences.getInstance();
    } catch (_) {/* storage blocked: defaults apply, nothing is remembered */}
    final p = _prefs;
    if (p != null) {
      enabled = p.getBool('safe.enabled') ?? enabled;
      autoLockMinutes = p.getInt('safe.auto_lock') ?? autoLockMinutes;
      hideNotifications = p.getBool('safe.hide_notifications') ?? hideNotifications;
      hideInAppSwitcher = p.getBool('safe.hide_switcher') ?? hideInAppSwitcher;
      requirePin = p.getBool('safe.require_pin') ?? requirePin;
      _pinHash = p.getString('safe.pin_hash');
      _pinSalt = p.getString('safe.pin_salt');
    }
    if (_pinHash == null) requirePin = false;
    loaded = true;
    await applyPlatformPrivacy();
    notifyListeners();
  }

  /// Change settings. Saved on the phone at once and, if she is signed in, on her case.
  Future<void> update({bool? enabled, int? autoLockMinutes, bool? hideNotifications, bool? hideInAppSwitcher, bool? requirePin}) async {
    if (autoLockMinutes != null && !lockChoices.contains(autoLockMinutes)) throw ArgumentError('auto-lock choice');
    if (requirePin == true && !hasPin) throw StateError('set a PIN first');
    this.enabled = enabled ?? this.enabled;
    this.autoLockMinutes = autoLockMinutes ?? this.autoLockMinutes;
    this.hideNotifications = hideNotifications ?? this.hideNotifications;
    this.hideInAppSwitcher = hideInAppSwitcher ?? this.hideInAppSwitcher;
    this.requirePin = requirePin ?? this.requirePin;
    await _save();
    await applyPlatformPrivacy();
    notifyListeners();
    await pushToServer();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setBool('safe.enabled', enabled);
    await p.setInt('safe.auto_lock', autoLockMinutes);
    await p.setBool('safe.hide_notifications', hideNotifications);
    await p.setBool('safe.hide_switcher', hideInAppSwitcher);
    await p.setBool('safe.require_pin', requirePin);
  }

  Map<String, dynamic> toServer() => {
        'enabled': enabled,
        'auto_lock_minutes': autoLockMinutes,
        'hide_notifications': hideNotifications,
        'hide_in_app_switcher': hideInAppSwitcher,
        'require_pin': requirePin,
        'exit_target': 'shop',
      };

  /// Best effort: the phone copy always works; the case copy follows when there is a connection.
  Future<void> pushToServer() async {
    if (!Api.instance.signedIn) return;
    try {
      await Api.instance.saveSafeMode(toServer());
    } catch (_) {}
  }

  /// After sign-in: if she already chose settings on this phone, they win and are copied to her case;
  /// on a phone where she never chose any, the settings saved on her case are applied.
  Future<void> syncAfterSignIn() async {
    if (_prefs?.containsKey('safe.enabled') == true) {
      await pushToServer();
    } else {
      await syncFromServer();
    }
  }

  /// Settings saved on her case are applied on this phone (the PIN stays phone-only).
  Future<void> syncFromServer() async {
    if (!Api.instance.signedIn) return;
    try {
      final m = await Api.instance.getSafeMode();
      enabled = m['enabled'] == true;
      final lock = m['auto_lock_minutes'];
      if (lock is int && lockChoices.contains(lock)) autoLockMinutes = lock;
      hideNotifications = m['hide_notifications'] != false;
      hideInAppSwitcher = m['hide_in_app_switcher'] != false;
      requirePin = m['require_pin'] == true && hasPin;
      await _save();
      await applyPlatformPrivacy();
      notifyListeners();
    } catch (_) {}
  }

  // ---------- PIN (phone only) ----------

  static String _hash(String salt, String pin) {
    // Salted and repeated so the stored value is not a plain digest. A 4–6 digit PIN is still guessable by someone
    // who copies the phone's storage: this is a screen lock, not encryption, and the app says so.
    List<int> d = utf8.encode('$salt:$pin');
    for (var i = 0; i < 20000; i++) {
      d = sha256.convert(d).bytes;
    }
    return base64Encode(d);
  }

  static bool validPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

  Future<void> setPin(String pin) async {
    if (!validPin(pin)) throw ArgumentError('PIN must be 4 to 6 digits');
    final r = Random.secure();
    _pinSalt = base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    _pinHash = _hash(_pinSalt!, pin);
    _wrongTries = 0;
    _lockedUntil = null;
    await _prefs?.setString('safe.pin_salt', _pinSalt!);
    await _prefs?.setString('safe.pin_hash', _pinHash!);
    requirePin = true;
    await _save();
    notifyListeners();
    await pushToServer();
  }

  Future<void> clearPin() async {
    _pinHash = null;
    _pinSalt = null;
    requirePin = false;
    await _prefs?.remove('safe.pin_salt');
    await _prefs?.remove('safe.pin_hash');
    await _save();
    notifyListeners();
    await pushToServer();
  }

  /// True if the PIN matches. After [maxPinTries] wrong tries, every try is refused for 5 minutes.
  bool checkPin(String pin) {
    if (!hasPin) return true;
    if (pinLocked) return false;
    final ok = _hash(_pinSalt!, pin) == _pinHash;
    if (ok) {
      _wrongTries = 0;
    } else if (++_wrongTries >= maxPinTries) {
      _wrongTries = 0;
      _lockedUntil = DateTime.now().add(const Duration(minutes: 5));
    }
    return ok;
  }

  // ---------- Auto-lock ----------

  DateTime? _backgroundSince;
  void wentToBackground([DateTime? at]) => _backgroundSince ??= at ?? DateTime.now();

  /// Called when the app comes back. True if it was away long enough that the shop must be shown.
  bool shouldLockOnReturn([DateTime? now]) {
    final since = _backgroundSince;
    _backgroundSince = null;
    if (since == null || autoLockMinutes == 0) return false;
    return (now ?? DateTime.now()).difference(since) >= Duration(minutes: autoLockMinutes);
  }

  /// Ask Android to blank the app's preview in recent apps and block screenshots. No effect on web or iOS (yet).
  Future<void> applyPlatformPrivacy() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('setSecure', hideInAppSwitcher);
    } catch (_) {/* platform without the channel: nothing to do */}
  }
}
