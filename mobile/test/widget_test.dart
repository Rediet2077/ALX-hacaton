import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/services/blob_store.dart';
import 'package:adera_mobile/services/local_vault.dart';
import 'package:adera_mobile/main.dart';

Future<void> launch(WidgetTester tester, {String? savedLanguage, Map<String, Object> safe = const {}}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  if (savedLanguage != null) await prefs.setString('language', savedLanguage);
  for (final e in safe.entries) {
    final v = e.value;
    if (v is bool) await prefs.setBool(e.key, v);
    if (v is int) await prefs.setInt(e.key, v);
    if (v is String) await prefs.setString(e.key, v);
  }
  final controller = LanguageController(prefs: prefs);
  await tester.runAsync(controller.init); // real asset I/O must not run inside fake time
  final safeMode = SafeModeController(prefs: prefs);
  await tester.runAsync(safeMode.init); // platform channel calls too
  final offline = OfflineSyncController(vault: LocalVault(blobs: PrefsBlobStore(prefs), prefs: prefs));
  await tester.runAsync(offline.load);
  await tester.pumpWidget(AderaApp(key: UniqueKey(), controller: controller, safeMode: safeMode, offline: offline, autoRetry: false));
  await tester.pumpAndSettle();
}

Future<void> toHome(WidgetTester tester) async {
  await tester.tap(find.text('Begin'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Skip'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue with private access'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first launch opens the start page, which offers the language and warns the app is not fully private', (tester) async {
    await launch(tester);
    expect(find.text('ADERA'), findsOneWidget);
    await tester.tap(find.byKey(const Key('splash_language')));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);
    for (final n in ['English', 'አማርኛ', 'Afaan Oromoo', 'ትግርኛ', 'Soomaali', 'Kiswahili']) {
      expect(find.text(n), findsWidgets, reason: n);
    }
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('ADERA'), findsOneWidget);
    expect(find.text('This is not fully private. Use a phone you trust.'), findsOneWidget);
    await tester.tap(find.text('Begin'));
    await tester.pumpAndSettle();
    expect(find.text('Get support, your way'), findsOneWidget);
    expect(find.text('Quick exit'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Keep what matters'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('How would you like to continue?'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Create an account'), findsOneWidget);
  });

  testWidgets('a saved language skips the language screen and is used straight away', (tester) async {
    await launch(tester, savedLanguage: 'sw');
    expect(find.text('Choose your language'), findsNothing);
    expect(find.text('Hii si ya siri kabisa. Tumia simu unayoiamini.'), findsOneWidget);
    expect(find.text('Anza'), findsOneWidget);
  });

  testWidgets('choosing a language changes the screen at once, and the choice is saved', (tester) async {
    await launch(tester);
    await tester.tap(find.byKey(const Key('splash_language')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('lang_am')));
      await Future<void>.delayed(const Duration(milliseconds: 300)); // the language file loads in real time
    });
    await tester.pumpAndSettle();
    expect(find.text('ቋንቋዎን ይምረጡ'), findsOneWidget);
    expect(find.textContaining('ረቂቆች'), findsOneWidget); // honest: translations are drafts
    expect((await SharedPreferences.getInstance()).getString('language'), 'am');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('lang_en')));
      await Future<void>.delayed(const Duration(milliseconds: 300)); // the language file loads in real time
    });
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);
  });

  testWidgets('every language renders the home screen without blanks or raw keys', (tester) async {
    for (final code in ['en', 'am', 'om', 'ti', 'so', 'sw']) {
      await launch(tester, savedLanguage: code);
      await tester.tap(find.byType(FilledButton).first); // Begin
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton).first); // Skip
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).first); // private access
      await tester.pumpAndSettle();
      expect(find.text('…'), findsNothing, reason: code);
      expect(find.textContaining('shell.'), findsNothing, reason: code);
      expect(find.byKey(const Key('home_story')), findsOneWidget, reason: code);
      expect(tester.takeException(), isNull, reason: code);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('private access opens the home tab with the five-tab bar and the design list', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await toHome(tester);
    expect(find.text('You are welcome here'), findsOneWidget);
    for (final label in ['Home', 'Get help', 'Services', 'Requests', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Tell your story'), findsOneWidget);
    expect(find.text('Emergency help'), findsOneWidget);
    expect(find.text('My permissions'), findsOneWidget);
    await tester.tap(find.text('Requests').last);
    await tester.pumpAndSettle();
    expect(find.text('My requests'), findsWidgets);
    expect(find.text('Create a private account'), findsOneWidget);
  });

  testWidgets('Tell your story needs a private account and says so kindly', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await toHome(tester);
    await tester.tap(find.byKey(const Key('home_story')));
    await tester.pumpAndSettle();
    expect(find.text('You need a private account for this'), findsOneWidget);
  });

  testWidgets('quick exit shows the shopping screen with no mention of the app or of help', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await tester.tap(find.text('Begin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick exit'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shop_screen')), findsOneWidget);
    expect(find.text('Popular now'), findsOneWidget);
    for (final w in ['ADERA', 'Adera', 'private', 'help', 'Quick exit', 'violence', 'support']) {
      expect(find.textContaining(w), findsNothing, reason: w);
    }
  });

  testWidgets('the shop works like a shop: categories, search, favourites, out of stock', (tester) async {
    await launch(tester, savedLanguage: 'en', safe: {'safe.enabled': true});
    expect(find.byKey(const Key('shop_screen')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shop_search')), 'kettle');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Electric kettle'), findsOneWidget);
    expect(find.text('Hand soap'), findsNothing);
    await tester.tap(find.byKey(const Key('fav_kettle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favourites').last);
    await tester.pumpAndSettle();
    expect(find.text('Electric kettle'), findsOneWidget);
    await tester.tap(find.text('Electric kettle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to basket'));
    await tester.pumpAndSettle();
    expect(find.text('Sorry, this item is out of stock.'), findsOneWidget);
  });

  testWidgets('with Safe Mode on, the app opens on the shop; Sign in without a PIN goes back to the app', (tester) async {
    await launch(tester, savedLanguage: 'en', safe: {'safe.enabled': true});
    expect(find.byKey(const Key('shop_screen')), findsOneWidget);
    expect(find.text('ADERA'), findsNothing);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shop_sign_in')));
    await tester.pumpAndSettle();
    expect(find.text('ADERA'), findsOneWidget);
  });

  testWidgets('a Safe Mode PIN is needed to leave the shop; a wrong PIN keeps the shop', (tester) async {
    await launch(tester, savedLanguage: 'en', safe: {'safe.enabled': true});
    await tester.runAsync(() => SafeModeController.instance.setPin('2468'));
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shop_sign_in')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shop_pin')), '1111');
    await tester.tap(find.byKey(const Key('shop_pin_ok')));
    await tester.pumpAndSettle();
    expect(find.text('That PIN is not right'), findsOneWidget);
    expect(find.text('ADERA'), findsNothing);
    await tester.enterText(find.byKey(const Key('shop_pin')), '2468');
    await tester.tap(find.byKey(const Key('shop_pin_ok')));
    await tester.pumpAndSettle();
    expect(find.text('ADERA'), findsOneWidget);
  });

  testWidgets('Safe Mode settings are under Profile and are kept on the phone', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await toHome(tester);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_safe_mode')));
    await tester.pumpAndSettle();
    expect(find.textContaining('does not erase'), findsOneWidget);
    await tester.tap(find.byKey(const Key('safe_enabled')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('safe_lock_15')));
    await tester.tap(find.byKey(const Key('safe_lock_15')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('safe.enabled'), isTrue);
    expect(prefs.getInt('safe.auto_lock'), 15);
  });

  testWidgets('Saved on this phone opens from Home without signing in, with record buttons and the consent note', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await toHome(tester);
    await tester.ensureVisible(find.byKey(const Key('home_outbox')));
    expect(find.text('Record without internet, send when you are ready'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home_outbox')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved on this phone.'), findsOneWidget);
    expect(find.byKey(const Key('outbox_record_story')), findsOneWidget);
    expect(find.byKey(const Key('outbox_record_evidence')), findsOneWidget);
    expect(find.textContaining('Nothing here is sent unless you tap Send'), findsOneWidget);
    expect(find.byKey(const Key('send_all')), findsNothing);
  });
}
