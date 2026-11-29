import 'package:flutter_test/flutter_test.dart';
import 'package:foodbridge/core/providers/app_providers.dart';

void main() {
  group('Cryptographic UUID Generator', () {
    test('generates valid prefixed RFC 4122 v4 IDs', () {
      final id = generateUniqueId('d');
      expect(id.startsWith('d_'), isTrue);

      final uuidPart = id.substring(2);
      final uuidRegex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(uuidRegex.hasMatch(uuidPart), isTrue);
    });

    test('generates 500 unique IDs without collision', () {
      final ids = <String>{};
      for (var i = 0; i < 500; i++) {
        final newId = generateUniqueId('test');
        expect(ids.contains(newId), isFalse, reason: 'Duplicate ID detected: $newId');
        ids.add(newId);
      }
      expect(ids.length, equals(500));
    });
  });

  group('Model Serialization & Deserialization', () {
    test('Donation JSON serialization roundtrip with userId', () {
      final now = DateTime.now();
      final donation = Donation(
        id: generateUniqueId('d'),
        userId: 'usr_123',
        foodName: 'Fresh Apples',
        category: 'Produce',
        quantity: '15',
        unit: 'kg',
        servings: 60,
        condition: 'Chilled',
        isUrgent: true,
        postedAt: now,
        status: DonationStatus.pending,
      );

      final json = donation.toJson();
      expect(json['id'], equals(donation.id));
      expect(json['user_id'], equals('usr_123'));
      expect(json['food_name'], equals('Fresh Apples'));
      expect(json['status'], equals('pending'));

      final parsed = Donation.fromJson(json);
      expect(parsed.id, equals(donation.id));
      expect(parsed.userId, equals(donation.userId));
      expect(parsed.foodName, equals(donation.foodName));
      expect(parsed.status, equals(DonationStatus.pending));
    });

    test('Donation copyWith updates status and matched NGO properly', () {
      final donation = Donation(
        id: 'd_test',
        foodName: 'Cooked Meals',
        category: 'Cooked',
        quantity: '20',
        unit: 'meals',
        servings: 20,
        condition: 'Fresh',
        isUrgent: false,
        postedAt: DateTime.now(),
        status: DonationStatus.pending,
      );

      final matched = donation.copyWith(
        status: DonationStatus.matched,
        matchedNgo: 'Helping Hands',
      );
      expect(matched.status, equals(DonationStatus.matched));
      expect(matched.matchedNgo, equals('Helping Hands'));

      final delivered = matched.copyWith(status: DonationStatus.delivered);
      expect(delivered.status, equals(DonationStatus.delivered));
      expect(delivered.matchedNgo, equals('Helping Hands'));
    });

    test('RiderJob JSON serialization and copyWith', () {
      final job = RiderJob(
        id: generateUniqueId('j'),
        donationId: 'd_123',
        assignedRiderId: 'rider_99',
        foodQuantity: '10 kg',
        ngoName: 'City Shelter',
        pickupDistance: '1.5 km',
        dropDistance: '3.0 km',
        estTime: '15 min',
        isUrgent: true,
      );

      final json = job.toJson();
      expect(json['assigned_rider_id'], equals('rider_99'));
      expect(json['status'], equals('available'));

      final parsed = RiderJob.fromJson(json);
      expect(parsed.assignedRiderId, equals('rider_99'));
      expect(parsed.ngoName, equals('City Shelter'));

      final inTransit = parsed.copyWith(status: 'in_transit');
      expect(inTransit.status, equals('in_transit'));
    });

    test('NgoRequest JSON serialization and copyWith', () {
      final req = NgoRequest(
        id: generateUniqueId('r'),
        userId: 'ngo_user_1',
        ngoName: 'Food Bank',
        category: 'Dry Ration',
        peopleCount: 150,
        requiredBy: 'Tonight 9 PM',
        urgency: 'High',
        status: 'open',
        distance: 2.4,
      );

      final json = req.toJson();
      expect(json['user_id'], equals('ngo_user_1'));
      expect(json['people_count'], equals(150));

      final parsed = NgoRequest.fromJson(json);
      expect(parsed.id, equals(req.id));
      expect(parsed.peopleCount, equals(150));
    });
  });

  group('AuthSession State Verification', () {
    test('default session is unauthenticated', () {
      const session = AuthSession();
      expect(session.isLoggedIn, isFalse);
      expect(session.isInitialized, isFalse);
      expect(session.userId, isNull);
    });

    test('copyWith updates session fields correctly', () {
      const session = AuthSession();
      final loggedIn = session.copyWith(
        userId: 'u_1',
        role: 'donor',
        isLoggedIn: true,
        isInitialized: true,
      );
      expect(loggedIn.isLoggedIn, isTrue);
      expect(loggedIn.isInitialized, isTrue);
      expect(loggedIn.role, equals('donor'));
      expect(loggedIn.userId, equals('u_1'));
    });
  });
}
