import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/features/ngo/ngo_home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uses the built-in demo requests: "Helping Hands Foundation" (open),
/// "City Orphanage" (matched) and a third open request.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openRequestsTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: NgoHomeScreen())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Requests'));
    await tester.pumpAndSettle();
  }

  testWidgets('open requests show Edit, matched requests do not',
      (tester) async {
    await openRequestsTab(tester);

    // Two open requests and one matched request in the demo data.
    expect(find.text('Edit'), findsNWidgets(2));
    expect(find.text('Mark fulfilled'), findsNWidgets(3));
  });

  testWidgets('mark fulfilled asks first and then removes the buttons',
      (tester) async {
    await openRequestsTab(tester);

    await tester.tap(find.text('Mark fulfilled').first);
    await tester.pumpAndSettle();
    expect(find.text('Mark as fulfilled?'), findsOneWidget);

    // Cancel leaves everything as it was.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Mark fulfilled'), findsNWidgets(3));

    await tester.tap(find.text('Mark fulfilled').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Mark fulfilled').last);
    await tester.pumpAndSettle();

    expect(find.text('FULFILLED'), findsOneWidget);
    expect(find.text('Mark fulfilled'), findsNWidgets(2));
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Request marked as fulfilled.'), findsOneWidget);
  });

  testWidgets('edit sheet saves new details', (tester) async {
    await openRequestsTab(tester);

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit request'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Number of People to Feed'), '321');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Edit request'), findsNothing);
    expect(find.text('321 people'), findsOneWidget);
    expect(find.text('Request updated.'), findsOneWidget);
  });

  testWidgets('edit sheet rejects an invalid people count', (tester) async {
    await openRequestsTab(tester);

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Number of People to Feed'), '0');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a number greater than 0'), findsOneWidget);
    expect(find.text('Edit request'), findsOneWidget); // sheet stays open
  });
}
