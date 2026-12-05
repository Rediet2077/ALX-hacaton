import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/views/services_map.dart';

void main() {
  Future<List<Map<String, dynamic>>> pump(WidgetTester tester, List<Map<String, dynamic>> services) async {
    SharedPreferences.setMockInitialValues({});
    final lang = LanguageController(prefs: await SharedPreferences.getInstance());
    await tester.runAsync(lang.init);
    final opened = <Map<String, dynamic>>[];
    await tester.pumpWidget(LanguageScope(
      controller: lang,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: ServicesMap(services: services, onOpen: opened.add)))),
    ));
    await tester.pump();
    return opened;
  }

  final demo = [
    {'id': 1, 'name': 'Demo Health Centre A', 'type': 'health', 'area': 'Demo Area 1', 'latitude': 9.018, 'longitude': 38.75, 'location_is_demo': true},
    {'id': 2, 'name': 'Demo Legal Aid', 'type': 'legal', 'area': 'Demo Area 1', 'latitude': 9.03, 'longitude': 38.74, 'location_is_demo': true},
    {'id': 3, 'name': 'No Pin', 'type': 'legal', 'area': 'X'},
  ];

  testWidgets('pins for placed services, demo places are labelled, tapping a pin opens it', (tester) async {
    final opened = await pump(tester, demo);
    expect(find.byKey(const Key('services_map_view')), findsOneWidget);
    expect(find.textContaining('made-up places'), findsOneWidget);
    expect(find.textContaining('1 services have no map position'), findsOneWidget);
    expect(find.byKey(const Key('pin_3')), findsNothing);
    await tester.tap(find.byKey(const Key('pin_1')));
    await tester.pump();
    expect(find.byKey(const Key('map_selected')), findsOneWidget);
    expect(find.text('Demo location, not a real place'), findsOneWidget);
    await tester.tap(find.text('See this service'));
    expect(opened.single['id'], 1);
  });

  testWidgets('with no positions it says so instead of an empty map', (tester) async {
    await pump(tester, [demo[2]]);
    expect(find.byKey(const Key('services_map_view')), findsNothing);
    expect(find.textContaining('has a map position yet'), findsOneWidget);
  });
}
