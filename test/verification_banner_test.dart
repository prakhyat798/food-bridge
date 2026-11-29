import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/core/data/foodbridge_repository.dart';
import 'package:foodbridge/core/providers/app_providers.dart';
import 'package:foodbridge/features/shared/widgets/verification_banner.dart';

class _FakeAuth extends AuthNotifier {
  _FakeAuth(this._session) : super(FoodBridgeRepository());

  final AuthSession _session;

  @override
  Future<void> init() async => state = _session;
}

Future<void> _pump(WidgetTester tester, AuthSession session) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [authProvider.overrideWith((ref) => _FakeAuth(session))],
    child: MaterialApp(
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Column(children: [
            const VerificationBanner(),
            ElevatedButton(
              onPressed: () => blockIfUnverified(context, ref),
              child: const Text('Act'),
            ),
          ]),
        ),
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  const unverifiedNgo = AuthSession(
    userId: 'u1',
    role: 'ngo',
    isLoggedIn: true,
    isInitialized: true,
    needsVerification: true,
  );

  testWidgets('unverified NGO sees the banner and actions are blocked',
      (tester) async {
    await _pump(tester, unverifiedNgo);
    expect(find.text('Awaiting verification'), findsOneWidget);

    await tester.tap(find.text('Act'));
    await tester.pump();
    expect(find.text(verificationPendingMessage), findsNWidgets(2));
  });

  testWidgets('verified accounts see no banner and are not blocked',
      (tester) async {
    await _pump(tester, unverifiedNgo.copyWith(needsVerification: false));
    expect(find.text('Awaiting verification'), findsNothing);

    await tester.tap(find.text('Act'));
    await tester.pump();
    expect(find.text(verificationPendingMessage), findsNothing);
  });
}
