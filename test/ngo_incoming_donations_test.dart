import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/core/data/foodbridge_repository.dart';
import 'package:foodbridge/core/providers/app_providers.dart';

/// Demo donations: d1 is matched to request r1 ("Helping Hands Foundation"),
/// d2 to request r2 ("City Orphanage"), d3 is unmatched.
ProviderContainer _containerFor(List<NgoRequest> ownRequests) {
  final container = ProviderContainer(overrides: [
    donationsProvider
        .overrideWith((ref) => DonationsNotifier(FoodBridgeRepository())),
    ngoOwnRequestsProvider.overrideWith((ref) => ownRequests),
  ]);
  addTearDown(container.dispose);
  return container;
}

NgoRequest _request(String id, String name) => NgoRequest(
      id: id,
      ngoName: name,
      category: 'Cooked Meals',
      peopleCount: 10,
      requiredBy: 'Today',
      urgency: 'Normal',
      status: 'open',
      distance: 1,
    );

void main() {
  test('an NGO sees donations matched to its own request', () {
    final container =
        _containerFor([_request('r1', 'Helping Hands Foundation')]);

    final incoming = container.read(ngoIncomingDonationsProvider);
    expect(incoming.map((d) => d.id), ['d1']);
  });

  test('an NGO with the same name but a different request sees nothing', () {
    final container =
        _containerFor([_request('r_other', 'Helping Hands Foundation')]);

    expect(container.read(ngoIncomingDonationsProvider), isEmpty);
  });

  test('matched_request_id is read from the database but never sent', () {
    final donation = Donation.fromJson({
      'id': 'd_x',
      'food_name': 'Rice',
      'category': 'Cooked Meals',
      'quantity': '1',
      'unit': 'kg',
      'servings': 4,
      'condition': 'Fresh',
      'posted_at': DateTime.now().toIso8601String(),
      'status': 'matched',
      'matched_ngo': 'Helping Hands',
      'matched_request_id': 'r_42',
    });
    expect(donation.matchedRequestId, 'r_42');
    expect(donation.toJson().containsKey('matched_request_id'), isFalse);
  });
}
