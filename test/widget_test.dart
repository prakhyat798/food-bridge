import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foodbridge/main.dart';

void main() {
  testWidgets('FoodBridgeApp builds smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FoodBridgeApp()));
    expect(find.byType(FoodBridgeApp), findsOneWidget);
    // Advance timers so SplashScreen transitions cleanly to Onboarding
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(FoodBridgeApp), findsOneWidget);
  });

  testWidgets('desktop demo layout shows the presentation frame',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: FoodBridgeApp()));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Donors list surplus food'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
