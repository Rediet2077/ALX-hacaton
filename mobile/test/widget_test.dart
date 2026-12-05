import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/main.dart';

Future<void> launch(WidgetTester tester, {String? savedLanguage}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  if (savedLanguage != null) await prefs.setString('language', savedLanguage);
  final controller = LanguageController(prefs: prefs);
  await tester.runAsync(controller.init); // real asset I/O must not run inside fake time
  await tester.pumpWidget(AderaApp(key: UniqueKey(), controller: controller));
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
  testWidgets('first launch asks for a language, then the splash warns the app is not fully private', (tester) async {
    await launch(tester);
    expect(find.text('Choose your language'), findsOneWidget);
    for (final n in ['English', 'አማርኛ', 'Afaan Oromoo', 'ትግርኛ', 'Soomaali', 'Kiswahili']) {
      expect(find.text(n), findsWidgets, reason: n);
    }
    await tester.tap(find.byKey(const Key('lang_continue')));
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

  testWidgets('quick exit shows a neutral page with no mention of the app', (tester) async {
    await launch(tester, savedLanguage: 'en');
    await tester.tap(find.text('Begin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick exit'));
    await tester.pumpAndSettle();
    expect(find.text('No notes yet'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
  });
}
