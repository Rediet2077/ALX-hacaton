import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/views/recording_panel.dart';
import 'fakes.dart';

/// Stream and recorder hops finish on the real event loop, so let it turn before the next look.
Future<void> real(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await t.pump();
}

void main() {
  Future<(RecordingController, FakeRecorder, List<int>)> pump(WidgetTester tester, {bool permission = true, bool failUpload = false}) async {
    SharedPreferences.setMockInitialValues({});
    final lang = LanguageController(prefs: await SharedPreferences.getInstance());
    await tester.runAsync(lang.init);
    final rec = FakeRecorder(permission: permission);
    final c = RecordingController(recorder: rec, player: FakePlayer());
    final uploads = <int>[];
    await tester.pumpWidget(LanguageScope(
      controller: lang,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RecordingPanel(
              c: c,
              onSave: () => c.save((b, m, ms, sha, p) async {
                uploads.add(b.length);
                if (failUpload) throw ApiError('No connection', 0);
                p(1);
                return {'id': 7};
              }),
            ),
          ),
        ),
      ),
    ));
    return (c, rec, uploads);
  }

  testWidgets('big mic, timer, pause, resume, stop, play, then save shows saved and keeps nothing', (tester) async {
    final (c, _, uploads) = await pump(tester);
    expect(find.text('Start recording'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mic')));
    await real(tester);
    expect(find.text('Recording…'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pause')));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.byKey(const Key('resume')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('stop')));
    await real(tester);
    expect(find.text('Listen to your recording'), findsOneWidget);
    await tester.tap(find.byKey(const Key('play')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('save')));
    await real(tester);
    expect(uploads, [2000]);
    expect(find.textContaining('Saved.'), findsOneWidget);
    expect(find.textContaining('Only you can listen'), findsOneWidget);
    expect(c.clip, isNull);
    c.dispose();
  });

  testWidgets('permission denied explains calmly and offers a way back', (tester) async {
    final (c, _, _) = await pump(tester, permission: false);
    await tester.tap(find.byKey(const Key('mic')));
    await real(tester);
    expect(find.textContaining('microphone is off'), findsOneWidget);
    expect(find.text('Allow microphone'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    c.dispose();
  });

  testWidgets('a failed upload says it was not saved, keeps the recording and offers to try again', (tester) async {
    final (c, _, uploads) = await pump(tester, failUpload: true);
    await tester.tap(find.byKey(const Key('mic')));
    await real(tester);
    await tester.tap(find.byKey(const Key('stop')));
    await real(tester);
    await tester.tap(find.byKey(const Key('save')));
    await real(tester);
    expect(uploads, [2000]);
    expect(find.textContaining('It was not saved'), findsOneWidget);
    expect(find.textContaining('Saved.'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    expect(c.clip, isNotNull);
    c.dispose();
  });

  testWidgets('delete asks first, then clears the recording', (tester) async {
    final (c, _, _) = await pump(tester);
    await tester.tap(find.byKey(const Key('mic')));
    await real(tester);
    await tester.tap(find.byKey(const Key('stop')));
    await real(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this recording?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_delete')));
    await tester.pumpAndSettle();
    expect(c.clip, isNull);
    expect(find.text('Start recording'), findsOneWidget);
    c.dispose();
  });
}
