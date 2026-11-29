import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/foodbridge_repository.dart';
import '../config/supabase_config.dart';

// ─────────────────────────────────────────────────────────
// Cryptographic UUID Generator (RFC 4122 v4)
// ─────────────────────────────────────────────────────────

String generateUniqueId(String prefix) {
  final rnd = Random.secure();
  final values = List<int>.generate(16, (i) => rnd.nextInt(256));
  values[6] = (values[6] & 0x0f) | 0x40; // Version 4
  values[8] = (values[8] & 0x3f) | 0x80; // Variant 1
  final hex = values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  final uuid =
      '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  return '${prefix}_$uuid';
}

// ─────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────

enum DonationStatus { pending, matched, inTransit, delivered }

class Donation {
  final String id;
  final String? userId;
  final String foodName;
  final String category;
  final String quantity;
  final String unit;
  final int servings;
  final String condition;
  final bool isUrgent;
  final DateTime postedAt;
  final DonationStatus status;
  /// Display name of the matched NGO.
  final String? matchedNgo;

  /// ID of the exact NGO request this donation was matched to. Set only by
  /// the database matching function; never sent on insert.
  final String? matchedRequestId;
  final String? riderId;

  const Donation({
    required this.id,
    this.userId,
    required this.foodName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.servings,
    required this.condition,
    required this.isUrgent,
    required this.postedAt,
    required this.status,
    this.matchedNgo,
    this.matchedRequestId,
    this.riderId,
  });

  Donation copyWith({
    String? id,
    String? userId,
    String? foodName,
    String? category,
    String? quantity,
    String? unit,
    int? servings,
    String? condition,
    bool? isUrgent,
    DateTime? postedAt,
    DonationStatus? status,
    String? matchedNgo,
    String? matchedRequestId,
    String? riderId,
  }) {
    return Donation(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      foodName: foodName ?? this.foodName,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      servings: servings ?? this.servings,
      condition: condition ?? this.condition,
      isUrgent: isUrgent ?? this.isUrgent,
      postedAt: postedAt ?? this.postedAt,
      status: status ?? this.status,
      matchedNgo: matchedNgo ?? this.matchedNgo,
      matchedRequestId: matchedRequestId ?? this.matchedRequestId,
      riderId: riderId ?? this.riderId,
    );
  }

  factory Donation.fromJson(Map<String, dynamic> json) {
    final status = DonationStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => DonationStatus.pending,
    );

    return Donation(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      foodName: json['food_name'] as String,
      category: json['category'] as String,
      quantity: json['quantity'] as String,
      unit: json['unit'] as String,
      servings: (json['servings'] as num).toInt(),
      condition: json['condition'] as String,
      isUrgent: json['is_urgent'] as bool? ?? false,
      postedAt: DateTime.parse(json['posted_at'] as String),
      status: status,
      matchedNgo: json['matched_ngo'] as String?,
      matchedRequestId: json['matched_request_id'] as String?,
      riderId: json['rider_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (userId != null) 'user_id': userId,
        'food_name': foodName,
        'category': category,
        'quantity': quantity,
        'unit': unit,
        'servings': servings,
        'condition': condition,
        'is_urgent': isUrgent,
        'posted_at': postedAt.toUtc().toIso8601String(),
        'status': status.name,
        'matched_ngo': matchedNgo,
        'rider_id': riderId,
      };
}

class NgoRequest {
  final String id;
  final String? userId;
  final String ngoName;
  final String category;
  final int peopleCount;
  final String requiredBy;
  final String urgency;
  final String? notes;
  final String status;
  final double distance;

  const NgoRequest({
    required this.id,
    this.userId,
    required this.ngoName,
    required this.category,
    required this.peopleCount,
    required this.requiredBy,
    required this.urgency,
    this.notes,
    required this.status,
    required this.distance,
  });

  NgoRequest copyWith({
    String? id,
    String? userId,
    String? ngoName,
    String? category,
    int? peopleCount,
    String? requiredBy,
    String? urgency,
    String? notes,
    String? status,
    double? distance,
  }) {
    return NgoRequest(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      ngoName: ngoName ?? this.ngoName,
      category: category ?? this.category,
      peopleCount: peopleCount ?? this.peopleCount,
      requiredBy: requiredBy ?? this.requiredBy,
      urgency: urgency ?? this.urgency,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      distance: distance ?? this.distance,
    );
  }

  factory NgoRequest.fromJson(Map<String, dynamic> json) => NgoRequest(
        id: json['id'] as String,
        userId: json['user_id'] as String?,
        ngoName: json['ngo_name'] as String,
        category: json['category'] as String,
        peopleCount: (json['people_count'] as num).toInt(),
        requiredBy: json['required_by'] as String,
        urgency: json['urgency'] as String,
        notes: json['notes'] as String?,
        status: json['status'] as String,
        distance: (json['distance'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        if (userId != null) 'user_id': userId,
        'ngo_name': ngoName,
        'category': category,
        'people_count': peopleCount,
        'required_by': requiredBy,
        'urgency': urgency,
        'notes': notes,
        'status': status,
        'distance': distance,
      };
}

class RiderJob {
  final String id;
  final String donationId;
  final String? assignedRiderId;
  final String foodQuantity;
  final String ngoName;
  final String pickupDistance;
  final String dropDistance;
  final String estTime;
  final bool isUrgent;
  final String status;

  const RiderJob({
    required this.id,
    this.donationId = '',
    this.assignedRiderId,
    required this.foodQuantity,
    required this.ngoName,
    required this.pickupDistance,
    required this.dropDistance,
    required this.estTime,
    required this.isUrgent,
    this.status = 'available',
  });

  RiderJob copyWith({
    String? id,
    String? donationId,
    String? assignedRiderId,
    String? foodQuantity,
    String? ngoName,
    String? pickupDistance,
    String? dropDistance,
    String? estTime,
    bool? isUrgent,
    String? status,
  }) {
    return RiderJob(
      id: id ?? this.id,
      donationId: donationId ?? this.donationId,
      assignedRiderId: assignedRiderId ?? this.assignedRiderId,
      foodQuantity: foodQuantity ?? this.foodQuantity,
      ngoName: ngoName ?? this.ngoName,
      pickupDistance: pickupDistance ?? this.pickupDistance,
      dropDistance: dropDistance ?? this.dropDistance,
      estTime: estTime ?? this.estTime,
      isUrgent: isUrgent ?? this.isUrgent,
      status: status ?? this.status,
    );
  }

  factory RiderJob.fromJson(Map<String, dynamic> json) => RiderJob(
        id: json['id'] as String,
        donationId: json['donation_id'] as String? ?? '',
        assignedRiderId: json['assigned_rider_id'] as String?,
        foodQuantity: json['food_quantity'] as String,
        ngoName: json['ngo_name'] as String,
        pickupDistance: json['pickup_distance'] as String? ?? '0 km',
        dropDistance: json['drop_distance'] as String? ?? '0 km',
        estTime: json['est_time'] as String? ?? 'TBD',
        isUrgent: json['is_urgent'] as bool? ?? false,
        status: json['status'] as String? ?? 'available',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'donation_id': donationId,
        if (assignedRiderId != null) 'assigned_rider_id': assignedRiderId,
        'food_quantity': foodQuantity,
        'ngo_name': ngoName,
        'pickup_distance': pickupDistance,
        'drop_distance': dropDistance,
        'est_time': estTime,
        'is_urgent': isUrgent,
        'status': status,
      };
}

// ─────────────────────────────────────────────────────────
// Authentication & Session State
// ─────────────────────────────────────────────────────────

class AuthSession {
  final String? userId;
  final String? fullName;
  final String? email;
  final String? phone;
  final String? role; // 'donor', 'ngo', 'rider'
  final bool isLoggedIn;
  final bool isInitialized;

  /// True for a signed-in NGO or rider whose account an admin has not
  /// approved yet. The database enforces this; the app uses it to explain why
  /// actions are unavailable.
  final bool needsVerification;

  /// True when the account can approve NGOs and riders.
  final bool isAdmin;

  const AuthSession({
    this.userId,
    this.fullName,
    this.email,
    this.phone,
    this.role,
    this.isLoggedIn = false,
    this.isInitialized = false,
    this.needsVerification = false,
    this.isAdmin = false,
  });

  AuthSession copyWith({
    String? userId,
    String? fullName,
    String? email,
    String? phone,
    String? role,
    bool? isLoggedIn,
    bool? isInitialized,
    bool? needsVerification,
    bool? isAdmin,
  }) {
    return AuthSession(
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      isInitialized: isInitialized ?? this.isInitialized,
      needsVerification: needsVerification ?? this.needsVerification,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthSession> {
  AuthNotifier(this._repository) : super(const AuthSession()) {
    init();
  }

  final FoodBridgeRepository _repository;
  String? lastAuthError;

  Future<bool> _needsVerification(String? role) async {
    if (!_repository.isConfigured || (role != 'ngo' && role != 'rider')) {
      return false;
    }
    try {
      final verified = await _repository.fetchProfileVerified();
      // Unknown (column missing): let the database decide instead of locking
      // everyone out of the app.
      return verified == false;
    } catch (error, stackTrace) {
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  Future<bool> _isAdmin() async {
    if (!_repository.isConfigured) return false;
    try {
      return await _repository.isAdmin();
    } catch (error, stackTrace) {
      // Before the admin migration is applied the function does not exist.
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  /// Re-checks approval, e.g. after an admin verified the account.
  Future<bool> refreshVerification() async {
    if (!state.isLoggedIn) return false;
    final needs = await _needsVerification(state.role);
    if (mounted) state = state.copyWith(needsVerification: needs);
    return !needs;
  }

  Future<void> init() async {
    if (_repository.isConfigured && _repository.currentUser != null) {
      final user = _repository.currentUser!;
      final prefs = await SharedPreferences.getInstance();
      String? remoteRole;
      try {
        remoteRole = await _repository.fetchUserProfileRole();
        if (remoteRole == null) {
          final fallbackRole = prefs.getString('pending_email_role') ??
              (user.userMetadata?['role'] as String?);
          if (fallbackRole != null &&
              {'donor', 'ngo', 'rider'}.contains(fallbackRole)) {
            remoteRole = await _repository.upsertProfile(
              role: fallbackRole,
              email: user.email,
              fullName: user.userMetadata?['full_name'] as String?,
            );
            await prefs.remove('pending_email_role');
          }
        }
      } catch (error, stackTrace) {
        _repository.logRemoteError(error, stackTrace);
      }
      state = AuthSession(
        userId: user.id,
        fullName: user.userMetadata?['full_name'] as String?,
        email: user.email,
        phone: user.phone,
        role: remoteRole,
        isLoggedIn: remoteRole != null,
        isInitialized: true,
        needsVerification: await _needsVerification(remoteRole),
        isAdmin: remoteRole != null && await _isAdmin(),
      );
    } else {
      // Local preferences are not proof of identity. In particular, never
      // restore a demo/offline session or a stale login without a Supabase
      // session; route guards rely on this state.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('is_logged_in');
      await prefs.remove('user_role');
      state = const AuthSession(isInitialized: true);
    }
  }

  Future<bool> createEmailAccount({
    required String email,
    required String password,
    required String role,
    required String fullName,
  }) async {
    lastAuthError = null;
    if (!_repository.isConfigured) {
      lastAuthError = 'Supabase is not configured in this build.';
      return false;
    }
    try {
      final result = await _repository.signUpWithEmailPassword(
        email: email.trim().toLowerCase(),
        password: password,
        fullName: fullName,
        role: role,
      );
      if (result.session != null) {
        await _completeEmailLogin(role);
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pending_email_role', role);
      }
      return true;
    } catch (error, stackTrace) {
      lastAuthError = _repository.formatAuthError(error);
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  Future<bool> loginWithEmailPassword({
    required String email,
    required String password,
    required String role,
  }) async {
    lastAuthError = null;
    if (!_repository.isConfigured) {
      lastAuthError = 'Supabase is not configured in this build.';
      return false;
    }
    try {
      await _repository.signInWithEmailPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      await _completeEmailLogin(role);
      return true;
    } catch (error, stackTrace) {
      lastAuthError = _repository.formatAuthError(error);
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  Future<bool> resendConfirmationEmail(String email) async {
    lastAuthError = null;
    if (!_repository.isConfigured) return false;
    try {
      await _repository.resendSignupConfirmation(email.trim().toLowerCase());
      return true;
    } catch (error, stackTrace) {
      lastAuthError = _repository.formatAuthError(error);
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  Future<void> _completeEmailLogin(String role) async {
    final user = _repository.currentUser;
    if (user == null) throw StateError('No authenticated user');
    final assignedRole = await _repository.upsertProfile(
      role: role,
      email: user.email,
      fullName: user.userMetadata?['full_name'] as String?,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_email_role');
    await prefs.setString('user_role', assignedRole);
    await prefs.setBool('is_logged_in', true);
    state = AuthSession(
      userId: user.id,
      fullName: user.userMetadata?['full_name'] as String?,
      email: user.email,
      phone: user.phone,
      role: assignedRole,
      isLoggedIn: true,
      isInitialized: true,
      needsVerification: await _needsVerification(assignedRole),
      isAdmin: await _isAdmin(),
    );
  }

  Future<bool> sendOtp(String phone) async {
    lastAuthError = null;
    if (SupabaseConfig.isDemo) return true;
    if (!_repository.isConfigured) return false;
    try {
      await _repository.signInWithOtp('+91$phone');
      return true;
    } catch (e, st) {
      lastAuthError = _repository.formatAuthError(e);
      _repository.logRemoteError(e, st);
      return false;
    }
  }

  Future<bool> sendEmailOtp(String email) async {
    lastAuthError = null;
    if (!_repository.isConfigured) {
      lastAuthError = 'Supabase is not configured in this build.';
      return false;
    }
    try {
      await _repository.signInWithEmailOtp(email.trim().toLowerCase());
      return true;
    } catch (e, st) {
      lastAuthError = _repository.formatAuthError(e);
      _repository.logRemoteError(e, st);
      return false;
    }
  }

  Future<bool> verifyEmailAndLogin({
    required String email,
    required String otp,
    required String role,
  }) async {
    lastAuthError = null;
    if (!_repository.isConfigured) return false;
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final res =
          await _repository.verifyEmailOtp(email: normalizedEmail, token: otp);
      final user = res?.user ?? _repository.currentUser;
      if (user == null) return false;
      final assignedRole = await _repository.upsertProfile(
        role: role,
        email: normalizedEmail,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_role', assignedRole);
      await prefs.setBool('is_logged_in', true);
      state = AuthSession(
        userId: user.id,
        fullName: user.userMetadata?['full_name'] as String?,
        email: user.email ?? normalizedEmail,
        phone: user.phone,
        role: assignedRole,
        isLoggedIn: true,
        isInitialized: true,
        needsVerification: await _needsVerification(assignedRole),
        isAdmin: await _isAdmin(),
      );
      return true;
    } catch (e, st) {
      lastAuthError = _repository.formatAuthError(e);
      _repository.logRemoteError(e, st);
      return false;
    }
  }

  Future<bool> verifyAndLogin({
    required String phone,
    required String otp,
    required String role,
  }) async {
    if (SupabaseConfig.isDemo) {
      if (otp != '1234') return false;
      state = AuthSession(
        userId: 'demo_$phone',
        phone: '+91$phone',
        role: role,
        isLoggedIn: true,
        isInitialized: true,
      );
      return true;
    }
    if (!_repository.isConfigured) return false;
    try {
      final res = await _repository.verifyOtp(phone: '+91$phone', token: otp);
      final user = res?.user ?? _repository.currentUser;
      if (user == null) return false;

      final assignedRole =
          await _repository.upsertProfile(role: role, phone: '+91$phone');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_role', assignedRole);
      await prefs.setBool('is_logged_in', true);
      state = AuthSession(
        userId: user.id,
        email: user.email,
        phone: user.phone ?? '+91$phone',
        role: assignedRole,
        isLoggedIn: true,
        isInitialized: true,
        needsVerification: await _needsVerification(assignedRole),
        isAdmin: await _isAdmin(),
      );
      return true;
    } catch (e, st) {
      _repository.logRemoteError(e, st);
      return false;
    }
  }

  Future<void> setRole(String role) async {
    if (!state.isLoggedIn || state.role != role) {
      throw StateError('Account roles cannot be changed from the client');
    }
  }

  Future<void> signOut() async {
    if (_repository.isConfigured) {
      await _repository.signOut();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('is_logged_in');
    await prefs.remove('user_role');
    state = const AuthSession(isInitialized: true);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthSession>((ref) {
  return AuthNotifier(ref.watch(foodBridgeRepositoryProvider));
});

// ─────────────────────────────────────────────────────────
// Legacy Role Persistence (kept for backward compatibility)
// ─────────────────────────────────────────────────────────

final savedRoleProvider = FutureProvider<String?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('user_role');
});

final currentRoleProvider = StateProvider<String?>((ref) => null);

Future<void> saveRole(String role) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('user_role', role);
}

final foodBridgeRepositoryProvider = Provider<FoodBridgeRepository>(
  (ref) => FoodBridgeRepository(),
);

// ─────────────────────────────────────────────────────────
// Shared Realtime Sync Bridge
// ─────────────────────────────────────────────────────────

// Realtime pushes changes instantly; this slow poll is only a safety net in
// case the Realtime connection drops (for example on a flaky mobile network).
const _fallbackRefreshInterval = Duration(seconds: 30);

final realtimeSyncProvider = Provider<void>((ref) {
  final repo = ref.watch(foodBridgeRepositoryProvider);
  if (!repo.isConfigured) return;

  final isLoggedIn = ref.watch(authProvider.select((s) => s.isLoggedIn));
  if (!isLoggedIn) return;

  Timer? debounce;
  void triggerSync() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 250), () {
      ref.read(donationsProvider.notifier).refresh();
      ref.read(ngoRequestsProvider.notifier).refresh();
      ref.read(riderJobsProvider.notifier).refresh();
    });
  }

  final channel = repo.subscribeToSharedTables(triggerSync);
  ref.onDispose(() {
    debounce?.cancel();
    repo.unsubscribeChannel(channel);
  });
});

// ─────────────────────────────────────────────────────────
// Donor Donations
// ─────────────────────────────────────────────────────────

class DonationsNotifier extends StateNotifier<List<Donation>> {
  DonationsNotifier(this._repository, {this.onCrossSync})
      : super(_mockDonations) {
    if (_repository.isConfigured) {
      state = const [];
      _loadRemote();
      _refreshTimer = Timer.periodic(
        _fallbackRefreshInterval,
        (_) => _loadRemote(),
      );
    }
  }

  final FoodBridgeRepository _repository;
  final void Function()? onCrossSync;
  Timer? _refreshTimer;
  bool _isLoadingRemote = false;

  static final _mockDonations = [
    Donation(
      id: 'd1',
      foodName: 'Rice and Lentil Curry',
      category: 'Cooked Meals',
      quantity: '5',
      unit: 'kg',
      servings: 30,
      condition: 'Freshly Prepared',
      isUrgent: true,
      postedAt: DateTime.now().subtract(const Duration(minutes: 40)),
      status: DonationStatus.inTransit,
      matchedNgo: 'Helping Hands Foundation',
      matchedRequestId: 'r1',
      riderId: 'R-201',
    ),
    Donation(
      id: 'd2',
      foodName: 'Mixed Vegetables',
      category: 'Raw Ingredients',
      quantity: '10',
      unit: 'kg',
      servings: 50,
      condition: 'Properly Stored (Cold)',
      isUrgent: false,
      postedAt: DateTime.now().subtract(const Duration(hours: 3)),
      status: DonationStatus.delivered,
      matchedNgo: 'City Orphanage',
      matchedRequestId: 'r2',
    ),
    Donation(
      id: 'd3',
      foodName: 'Assorted Baked Goods',
      category: 'Baked Goods',
      quantity: '2',
      unit: 'boxes',
      servings: 20,
      condition: 'Freshly Prepared',
      isUrgent: false,
      postedAt: DateTime.now().subtract(const Duration(minutes: 10)),
      status: DonationStatus.pending,
    ),
  ];

  Future<void> refresh() => _loadRemote();

  void clearRemote() {
    if (_repository.isConfigured && mounted) {
      state = const [];
    }
  }

  Future<void> _loadRemote() async {
    if (_isLoadingRemote || !mounted) return;
    if (_repository.isConfigured && _repository.currentUser == null) return;
    _isLoadingRemote = true;
    try {
      state = await _repository.fetchDonations();
    } catch (error, stackTrace) {
      _repository.logRemoteError(error, stackTrace);
    } finally {
      _isLoadingRemote = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<bool> addDonation(Donation donation) async {
    state = [donation, ...state];

    if (!_repository.isConfigured) return true;

    try {
      await _repository.insertDonation(donation);
      await _loadRemote();
      return true;
    } catch (error, stackTrace) {
      state = state.where((item) => item.id != donation.id).toList();
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  Future<bool> matchDonation(
      Donation donation, NgoRequest request, String foodQuantity) async {
    final ngoName = request.ngoName;
    if (!_repository.isConfigured) {
      state = [
        for (final item in state)
          if (item.id == donation.id)
            item.copyWith(
              status: DonationStatus.matched,
              matchedNgo: ngoName,
              matchedRequestId: request.id,
            )
          else
            item
      ];
      return true;
    }
    try {
      final jobId = await _repository.matchDonationAndCreateJob(
        donationId: donation.id,
        requestId: request.id,
        foodQuantity: foodQuantity,
        isUrgent: donation.isUrgent,
      );
      if (jobId == null) return false;
      state = [
        for (final item in state)
          if (item.id == donation.id)
            item.copyWith(
              status: DonationStatus.matched,
              matchedNgo: ngoName,
              matchedRequestId: request.id,
            )
          else
            item
      ];
      onCrossSync?.call();
      return true;
    } catch (error, stackTrace) {
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  /// Updates a donation's status in local state only (used by demo mode).
  /// With Supabase, donation status is owned by the database: the matching
  /// RPC and the rider-job trigger update it, and clients cannot write it.
  void updateStatus(String donationId, DonationStatus status) {
    state = [
      for (final item in state)
        if (item.id == donationId) item.copyWith(status: status) else item,
    ];
  }
}

final StateNotifierProvider<DonationsNotifier, List<Donation>>
    donationsProvider =
    StateNotifierProvider<DonationsNotifier, List<Donation>>((ref) {
  final notifier = DonationsNotifier(
    ref.watch(foodBridgeRepositoryProvider),
    onCrossSync: () {
      ref.read(ngoRequestsProvider.notifier).refresh();
      ref.read(riderJobsProvider.notifier).refresh();
    },
  );
  ref.listen<AuthSession>(authProvider, (prev, next) {
    if (next.isLoggedIn && (prev?.userId != next.userId || !(prev?.isLoggedIn ?? false))) {
      notifier.refresh();
    } else if (!next.isLoggedIn && next.isInitialized) {
      notifier.clearRemote();
    }
  });
  return notifier;
});

final donorDonationsProvider = Provider<List<Donation>>((ref) {
  ref.watch(realtimeSyncProvider);
  final userId = ref.watch(authProvider.select((session) => session.userId));
  final donations = ref.watch(donationsProvider);
  if (userId == null || userId.startsWith('demo_')) {
    return donations; // Offline demo donations have no owner.
  }
  return donations.where((donation) => donation.userId == userId).toList();
});

// ─────────────────────────────────────────────────────────
// NGO Requests
// ─────────────────────────────────────────────────────────

class NgoRequestsNotifier extends StateNotifier<List<NgoRequest>> {
  NgoRequestsNotifier(this._repository) : super(_mockRequests) {
    if (_repository.isConfigured) {
      state = const [];
      _loadRemote();
      _refreshTimer = Timer.periodic(
        _fallbackRefreshInterval,
        (_) => _loadRemote(),
      );
    }
  }

  final FoodBridgeRepository _repository;
  Timer? _refreshTimer;
  bool _isLoadingRemote = false;

  static final _mockRequests = [
    const NgoRequest(
      id: 'r1',
      ngoName: 'Helping Hands Foundation',
      category: 'Cooked Meals',
      peopleCount: 100,
      requiredBy: 'Before 7:00 PM',
      urgency: 'High',
      status: 'open',
      distance: 3.4,
    ),
    const NgoRequest(
      id: 'r2',
      ngoName: 'City Orphanage',
      category: 'Raw Ingredients',
      peopleCount: 40,
      requiredBy: 'Tomorrow',
      urgency: 'Normal',
      status: 'matched',
      distance: 5.1,
    ),
    const NgoRequest(
      id: 'r3',
      ngoName: 'Community Kitchen East',
      category: 'Packaged Food',
      peopleCount: 80,
      requiredBy: 'Anytime this week',
      urgency: 'Low',
      status: 'open',
      distance: 8.2,
    ),
  ];

  Future<void> refresh() => _loadRemote();

  void clearRemote() {
    if (_repository.isConfigured && mounted) {
      state = const [];
    }
  }

  Future<void> _loadRemote() async {
    if (_isLoadingRemote || !mounted) return;
    if (_repository.isConfigured && _repository.currentUser == null) return;
    _isLoadingRemote = true;
    try {
      state = await _repository.fetchNgoRequests();
    } catch (error, stackTrace) {
      _repository.logRemoteError(error, stackTrace);
    } finally {
      _isLoadingRemote = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<bool> addRequest(NgoRequest request) async {
    state = [request, ...state];

    if (!_repository.isConfigured) return true;

    try {
      await _repository.insertNgoRequest(request);
      await _loadRemote();
      return true;
    } catch (error, stackTrace) {
      state = state.where((item) => item.id != request.id).toList();
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }

  /// Saves edited details of an open request.
  Future<bool> updateRequestDetails(NgoRequest updated) {
    return _applyUpdate(updated, {
      'category': updated.category,
      'people_count': updated.peopleCount,
      'required_by': updated.requiredBy,
      'urgency': updated.urgency,
      'notes': updated.notes,
    });
  }

  /// Closes a request so donors no longer see it.
  Future<bool> markFulfilled(NgoRequest request) {
    return _applyUpdate(
      request.copyWith(status: 'fulfilled'),
      {'status': 'fulfilled'},
    );
  }

  Future<bool> _applyUpdate(
      NgoRequest updated, Map<String, dynamic> changes) async {
    final previous = state;
    state = [
      for (final item in state)
        if (item.id == updated.id) updated else item,
    ];
    if (!_repository.isConfigured) return true;
    try {
      final saved = await _repository.updateNgoRequest(updated.id, changes);
      if (!saved) throw StateError('NGO request update was not permitted');
      return true;
    } catch (error, stackTrace) {
      state = previous;
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }
}

final StateNotifierProvider<NgoRequestsNotifier, List<NgoRequest>>
    ngoRequestsProvider =
    StateNotifierProvider<NgoRequestsNotifier, List<NgoRequest>>((ref) {
  final notifier = NgoRequestsNotifier(ref.watch(foodBridgeRepositoryProvider));
  ref.listen<AuthSession>(authProvider, (prev, next) {
    if (next.isLoggedIn && (prev?.userId != next.userId || !(prev?.isLoggedIn ?? false))) {
      notifier.refresh();
    } else if (!next.isLoggedIn && next.isInitialized) {
      notifier.clearRemote();
    }
  });
  return notifier;
});

final ngoOwnRequestsProvider = Provider<List<NgoRequest>>((ref) {
  ref.watch(realtimeSyncProvider);
  final userId = ref.watch(authProvider.select((session) => session.userId));
  final requests = ref.watch(ngoRequestsProvider);
  if (userId == null || userId.startsWith('demo_')) return requests;
  return requests.where((request) => request.userId == userId).toList();
});

final ngoIncomingDonationsProvider = Provider<List<Donation>>((ref) {
  // Match on request IDs, not NGO names: two NGOs can share a name.
  final requestIds = ref
      .watch(ngoOwnRequestsProvider)
      .map((request) => request.id)
      .toSet();
  return ref
      .watch(donationsProvider)
      .where((donation) =>
          donation.matchedRequestId != null &&
          requestIds.contains(donation.matchedRequestId))
      .toList();
});

final ngoAvailableDonationsProvider = Provider<List<Donation>>((ref) {
  ref.watch(realtimeSyncProvider);
  return ref
      .watch(donationsProvider)
      .where((donation) =>
          donation.status == DonationStatus.pending &&
          donation.matchedNgo == null)
      .toList();
});

// ─────────────────────────────────────────────────────────
// Rider Jobs
// ─────────────────────────────────────────────────────────

class RiderJobsNotifier extends StateNotifier<List<RiderJob>> {
  RiderJobsNotifier(this._repository, {this.onCrossSync}) : super(_mockJobs) {
    if (_repository.isConfigured) {
      state = const [];
      _loadRemote();
      _refreshTimer = Timer.periodic(
        _fallbackRefreshInterval,
        (_) => _loadRemote(),
      );
    }
  }

  final FoodBridgeRepository _repository;
  final void Function()? onCrossSync;
  Timer? _refreshTimer;
  bool _isLoadingRemote = false;

  static const _mockJobs = [
    RiderJob(
      id: 'j1',
      foodQuantity: '50 Meals',
      ngoName: 'Helping Hands Foundation',
      pickupDistance: '1.2 km',
      dropDistance: '4.5 km',
      estTime: '25 min',
      isUrgent: true,
    ),
    RiderJob(
      id: 'j2',
      foodQuantity: '20 kg Veggies',
      ngoName: 'City Orphanage',
      pickupDistance: '3.0 km',
      dropDistance: '2.1 km',
      estTime: '18 min',
      isUrgent: false,
    ),
    RiderJob(
      id: 'j3',
      foodQuantity: '3 Boxes',
      ngoName: 'Community Kitchen East',
      pickupDistance: '0.8 km',
      dropDistance: '6.3 km',
      estTime: '35 min',
      isUrgent: false,
    ),
  ];

  Future<void> refresh() => _loadRemote();

  void clearRemote() {
    if (_repository.isConfigured && mounted) {
      state = const [];
    }
  }

  Future<void> _loadRemote() async {
    if (_isLoadingRemote || !mounted) return;
    if (_repository.isConfigured && _repository.currentUser == null) return;
    _isLoadingRemote = true;
    try {
      state = await _repository.fetchRiderJobs();
    } catch (error, stackTrace) {
      _repository.logRemoteError(error, stackTrace);
    } finally {
      _isLoadingRemote = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<bool> updateStatus(String jobId, String status) async {
    final previous = state;
    state = [
      for (final job in state)
        if (job.id == jobId)
          job.copyWith(
            status: status,
            assignedRiderId: status == 'accepted'
                ? _repository.currentUserId
                : job.assignedRiderId,
          )
        else
          job,
    ];
    if (!_repository.isConfigured) return true;
    try {
      final saved = await _repository.updateRiderJobStatus(jobId, status);
      if (!saved) throw StateError('Rider job update was not permitted');
      onCrossSync?.call();
      return true;
    } catch (error, stackTrace) {
      state = previous;
      _repository.logRemoteError(error, stackTrace);
      return false;
    }
  }
}

final StateNotifierProvider<RiderJobsNotifier, List<RiderJob>>
    riderJobsProvider =
    StateNotifierProvider<RiderJobsNotifier, List<RiderJob>>((ref) {
  final notifier = RiderJobsNotifier(
    ref.watch(foodBridgeRepositoryProvider),
    onCrossSync: () => ref.read(donationsProvider.notifier).refresh(),
  );
  ref.listen<AuthSession>(authProvider, (prev, next) {
    if (next.isLoggedIn && (prev?.userId != next.userId || !(prev?.isLoggedIn ?? false))) {
      notifier.refresh();
    } else if (!next.isLoggedIn && next.isInitialized) {
      notifier.clearRemote();
    }
  });
  return notifier;
});

// ─────────────────────────────────────────────────────────
// Rider Stats
// ─────────────────────────────────────────────────────────

class RiderStats {
  final double todayEarnings;
  final int totalDeliveries;
  final double rating;
  final int mealsRescued;

  const RiderStats({
    required this.todayEarnings,
    required this.totalDeliveries,
    required this.rating,
    required this.mealsRescued,
  });
}

final riderStatsProvider = Provider<RiderStats>((ref) {
  ref.watch(realtimeSyncProvider);
  if (SupabaseConfig.isDemo) {
    return const RiderStats(
      todayEarnings: 340.50,
      totalDeliveries: 87,
      rating: 4.9,
      mealsRescued: 1284,
    );
  }
  final userId = ref.watch(authProvider.select((session) => session.userId));
  if (userId == null) {
    return const RiderStats(
        todayEarnings: 0, totalDeliveries: 0, rating: 0, mealsRescued: 0);
  }
  final deliveredJobs = ref
      .watch(riderJobsProvider)
      .where(
          (job) => job.assignedRiderId == userId && job.status == 'delivered')
      .toList();
  final donationById = {
    for (final donation in ref.watch(donationsProvider)) donation.id: donation,
  };
  final mealsRescued = deliveredJobs.fold<int>(0, (total, job) {
    return total + (donationById[job.donationId]?.servings ?? 0);
  });
  return RiderStats(
    todayEarnings: 0,
    totalDeliveries: deliveredJobs.length,
    rating: 0,
    mealsRescued: mealsRescued,
  );
});
