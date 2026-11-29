import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/core/data/foodbridge_repository.dart';
import 'package:foodbridge/core/providers/app_providers.dart';

/// Pretends to be a live Supabase repository so the notifier takes its
/// "save to database" path, and lets each test decide whether saves succeed.
class _FakeLiveRepository extends FoodBridgeRepository {
  _FakeLiveRepository({this.saveSucceeds = true, this.throwOnSave = false});

  final bool saveSucceeds;
  final bool throwOnSave;
  final updates = <String, Map<String, dynamic>>{};

  @override
  bool get isConfigured => true;

  @override
  Future<void> insertNgoRequest(NgoRequest request) async {}

  @override
  Future<bool> updateNgoRequest(
      String requestId, Map<String, dynamic> changes) async {
    if (throwOnSave) throw Exception('network down');
    updates[requestId] = changes;
    return saveSucceeds;
  }

  @override
  void logRemoteError(Object error, StackTrace stackTrace) {}
}

const _openRequest = NgoRequest(
  id: 'r_test',
  userId: 'ngo_1',
  ngoName: 'Helping Hands',
  category: 'Cooked Meals',
  peopleCount: 50,
  requiredBy: 'Today 8 PM',
  urgency: 'Normal',
  notes: 'No nuts',
  status: 'open',
  distance: 1.5,
);

NgoRequest _edited() => const NgoRequest(
      id: 'r_test',
      userId: 'ngo_1',
      ngoName: 'Helping Hands',
      category: 'Packaged Food',
      peopleCount: 120,
      requiredBy: 'Tomorrow noon',
      urgency: 'High',
      notes: null,
      status: 'open',
      distance: 1.5,
    );

Future<NgoRequestsNotifier> _liveNotifier(_FakeLiveRepository repo) async {
  final notifier = NgoRequestsNotifier(repo);
  addTearDown(notifier.dispose);
  await notifier.addRequest(_openRequest);
  return notifier;
}

NgoRequest _find(NgoRequestsNotifier notifier, String id) =>
    notifier.debugState.firstWhere((r) => r.id == id);

void main() {
  group('NGO request updates (demo / offline mode)', () {
    test('mark fulfilled changes only that request', () async {
      final notifier = NgoRequestsNotifier(FoodBridgeRepository());
      addTearDown(notifier.dispose);
      final first = notifier.debugState.first;
      final others = notifier.debugState.skip(1).map((r) => r.status).toList();

      expect(await notifier.markFulfilled(first), isTrue);

      expect(_find(notifier, first.id).status, 'fulfilled');
      expect(notifier.debugState.skip(1).map((r) => r.status), others);
    });

    test('editing details updates the request locally', () async {
      final notifier = NgoRequestsNotifier(FoodBridgeRepository());
      addTearDown(notifier.dispose);
      final first = notifier.debugState.first;

      final updated = first.copyWith(peopleCount: 999, urgency: 'High');
      expect(await notifier.updateRequestDetails(updated), isTrue);

      expect(_find(notifier, first.id).peopleCount, 999);
      expect(_find(notifier, first.id).urgency, 'High');
    });
  });

  group('NGO request updates (live database)', () {
    test('mark fulfilled sends only the status column', () async {
      final repo = _FakeLiveRepository();
      final notifier = await _liveNotifier(repo);

      expect(await notifier.markFulfilled(_openRequest), isTrue);

      expect(repo.updates['r_test'], {'status': 'fulfilled'});
      expect(_find(notifier, 'r_test').status, 'fulfilled');
    });

    test('editing sends only editable columns and can clear notes', () async {
      final repo = _FakeLiveRepository();
      final notifier = await _liveNotifier(repo);

      expect(await notifier.updateRequestDetails(_edited()), isTrue);

      final sent = repo.updates['r_test']!;
      expect(sent.keys.toSet(),
          {'category', 'people_count', 'required_by', 'urgency', 'notes'});
      expect(sent['people_count'], 120);
      expect(sent['notes'], isNull);
      // Fixed columns must never be sent.
      for (final fixed in ['id', 'user_id', 'ngo_name', 'status', 'distance']) {
        expect(sent.containsKey(fixed), isFalse, reason: '$fixed was sent');
      }
      expect(_find(notifier, 'r_test').peopleCount, 120);
      expect(_find(notifier, 'r_test').notes, isNull);
    });

    test('rejected save rolls the card back', () async {
      final repo = _FakeLiveRepository(saveSucceeds: false);
      final notifier = await _liveNotifier(repo);

      expect(await notifier.markFulfilled(_openRequest), isFalse);
      expect(await notifier.updateRequestDetails(_edited()), isFalse);

      final current = _find(notifier, 'r_test');
      expect(current.status, 'open');
      expect(current.peopleCount, 50);
      expect(current.notes, 'No nuts');
    });

    test('network error rolls the card back', () async {
      final repo = _FakeLiveRepository(throwOnSave: true);
      final notifier = await _liveNotifier(repo);

      expect(await notifier.markFulfilled(_openRequest), isFalse);
      expect(_find(notifier, 'r_test').status, 'open');
    });
  });
}
