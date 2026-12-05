import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/models/language.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/localization_service.dart';

/// Owns the chosen language. Saves it on the phone (the language only) and on her case after sign-in.
class LanguageController extends ChangeNotifier {
  LanguageController({LocalizationService? service, SharedPreferences? prefs}) : service = service ?? LocalizationService(), _prefs = prefs;
  final LocalizationService service;
  SharedPreferences? _prefs;
  bool loaded = false;
  bool chosenBefore = false;

  String get code => service.code;
  AppLanguage get language => kLanguages.firstWhere((l) => l.code == code, orElse: () => kLanguages.first);
  Locale get locale => Locale(code);

  Future<void> init() async {
    if (loaded) return;
    try {
      _prefs ??= await SharedPreferences.getInstance();
    } catch (e) {
      // Storage can be blocked (private browsing). The app still works, in English, and just forgets the choice.
      // ignore: avoid_print
      print('language storage unavailable: $e');
    }
    final saved = _prefs?.getString('language');
    chosenBefore = saved != null;
    await service.load(kLanguages.any((l) => l.code == saved) ? saved! : kDefaultLanguage);
    await _formats();
    loaded = true;
    notifyListeners();
  }

  Future<void> _formats() async {
    try {
      await initializeDateFormatting(code); // date names for this language; English is used if the platform has none
    } catch (_) {}
  }

  /// Switch language now. The choice is kept, and sent to her case when she is signed in.
  Future<void> select(String c) async {
    await service.load(c);
    await _formats();
    chosenBefore = true;
    await _prefs?.setString('language', service.code);
    notifyListeners();
    if (Api.instance.signedIn) {
      try {
        await Api.instance.setLanguage(service.code);
      } catch (_) {/* the phone keeps the choice; the case copy is updated next time */}
    }
  }

  /// After sign-in, her saved choice on the server wins over the phone's.
  Future<void> syncFromServer() async {
    try {
      final c = await Api.instance.getLanguage();
      if (c != code && kLanguages.any((l) => l.code == c)) {
        await service.load(c);
        await _formats();
        await _prefs?.setString('language', service.code);
        notifyListeners();
      }
    } catch (_) {}
  }

  String t(String key, [Map<String, String>? args]) => service.t(key, args);

  // Formatting follows the language. If the platform has no data for it, English formatting is used.
  String _loc() => Intl.verifiedLocale(code, DateFormat.localeExists, onFailure: (_) => 'en')!;
  String date(DateTime d) {
    try {
      return DateFormat.yMMMd(_loc()).add_Hm().format(d.toLocal());
    } catch (_) {
      return DateFormat.yMMMd('en').add_Hm().format(d.toLocal()); // never let a missing locale break a screen
    }
  }
  String number(num n) => NumberFormat.decimalPattern(_loc()).format(n);
  String duration(int ms) {
    final s = ms ~/ 1000;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  String size(int bytes) {
    if (bytes < 1024) return '${number(bytes)} B';
    if (bytes < 1048576) return '${number((bytes / 1024).round())} KB';
    return '${NumberFormat('0.0', _loc()).format(bytes / 1048576)} MB';
  }
}

/// Gives every screen the controller and rebuilds them when the language changes.
class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({super.key, required LanguageController controller, required super.child}) : super(notifier: controller);
  static LanguageController of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<LanguageScope>()!.notifier!;
}

extension AderaText on BuildContext {
  /// Translated text for a key, in her language, with English as the fallback.
  String t(String key, [Map<String, String>? args]) => LanguageScope.of(this).t(key, args);
  LanguageController get lang => LanguageScope.of(this);
}
