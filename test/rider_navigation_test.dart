import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/features/rider/active_delivery_screen.dart';
import 'package:foodbridge/core/providers/app_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  GoRouter deliveryRouter() => GoRouter(
        initialLocation: '/rider/active-delivery',
        routes: [
          GoRoute(
            path: '/rider/active-delivery',
            builder: (_, __) => const ActiveDeliveryScreen(
              job: RiderJob(
                id: 'j1',
                foodQuantity: '50 meals',
                ngoName: 'Helping Hands',
                pickupDistance: '1 km',
                dropDistance: '2 km',
                estTime: '15 min',
                isUrgent: false,
              ),
            ),
          ),
          GoRoute(
            path: '/rider/home',
            builder: (_, state) => Scaffold(
              body: Text(state.uri.queryParameters['tab'] == 'jobs'
                  ? 'Available Jobs'
                  : 'Home'),
            ),
          ),
        ],
      );

  testWidgets('delivery back returns to available jobs even without history',
      (tester) async {
    final router = deliveryRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.tap(find.byIcon(LucideIcons.arrowLeft));
    await tester.pumpAndSettle();

    expect(find.text('Available Jobs'), findsOneWidget);
  });

  testWidgets('completed demo delivery returns to available jobs',
      (tester) async {
    final router = deliveryRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );

    await tester.tap(find.text('Arrived at Pickup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Pickup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arrived at Drop-off'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Delivery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return to Jobs'));
    await tester.pumpAndSettle();

    expect(find.text('Available Jobs'), findsOneWidget);
  });
}
