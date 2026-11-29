import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/core/data/admin_account.dart';
import 'package:foodbridge/core/data/foodbridge_repository.dart';
import 'package:foodbridge/core/providers/app_providers.dart';
import 'package:foodbridge/features/admin/admin_approvals_screen.dart';

class _FakeAdminRepository extends FoodBridgeRepository {
  final accounts = <AdminAccount>[
    const AdminAccount(
        id: 'u_ngo', role: 'ngo', verified: false,
        fullName: 'Asha Food Bank', email: 'asha@example.org'),
    const AdminAccount(
        id: 'u_rider', role: 'rider', verified: true,
        fullName: 'Ravi Kumar', email: 'ravi@example.org'),
  ];
  final calls = <String>[];

  @override
  Future<List<AdminAccount>> fetchAdminAccounts() async => List.of(accounts);

  @override
  Future<void> setAccountVerified(String userId, bool verified) async {
    calls.add('$userId:$verified');
    final i = accounts.indexWhere((a) => a.id == userId);
    accounts[i] = accounts[i].copyWith(verified: verified);
  }

  @override
  void logRemoteError(Object error, StackTrace stackTrace) {}
}

Future<_FakeAdminRepository> _pump(WidgetTester tester) async {
  final repo = _FakeAdminRepository();
  await tester.pumpWidget(ProviderScope(
    overrides: [foodBridgeRepositoryProvider.overrideWithValue(repo)],
    child: const MaterialApp(home: AdminApprovalsScreen()),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('pending tab lists accounts awaiting approval', (tester) async {
    await _pump(tester);

    expect(find.text('Asha Food Bank'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsNothing);
    expect(find.text('Pending · 1'), findsOneWidget);
    expect(find.text('Approved · 1'), findsOneWidget);
  });

  testWidgets('approve moves the account to the approved tab', (tester) async {
    final repo = await _pump(tester);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(repo.calls, ['u_ngo:true']);
    expect(find.text('No accounts waiting for approval.'), findsOneWidget);

    await tester.tap(find.text('Approved · 2'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Food Bank'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsOneWidget);
  });

  testWidgets('revoke asks first and cancel changes nothing', (tester) async {
    final repo = await _pump(tester);
    await tester.tap(find.text('Approved · 1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    expect(find.text('Revoke approval?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);

    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revoke access'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['u_rider:false']);
    expect(find.text('No approved accounts yet.'), findsOneWidget);
  });
}
