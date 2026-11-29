import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../providers/app_providers.dart';
import 'admin_account.dart';

class FoodBridgeRepository {
  FoodBridgeRepository()
      : _client = SupabaseConfig.isConfigured ? Supabase.instance.client : null;

  final SupabaseClient? _client;

  bool get isConfigured => _client != null;
  String? get currentUserId => _client?.auth.currentUser?.id;
  User? get currentUser => _client?.auth.currentUser;

  // ─────────────────────────────────────────────────────────
  // Authentication & Profile Helpers
  // ─────────────────────────────────────────────────────────

  Future<void> signInWithOtp(String phone) async {
    if (_client == null) return;
    await _client!.auth.signInWithOtp(phone: phone);
  }

  Future<void> signInWithEmailOtp(String email) async {
    if (_client == null) return;
    await _client!.auth.signInWithOtp(email: email);
  }

  Future<AuthResponse> signUpWithEmailPassword({
    required String email,
    required String password,
    required String fullName,
    String role = 'donor',
  }) async {
    if (_client == null) throw StateError('Supabase is not configured');
    return _client!.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName.trim(), 'role': role},
      emailRedirectTo: kIsWeb ? '${Uri.base.origin}/' : null,
    );
  }

  Future<void> resendSignupConfirmation(String email) async {
    if (_client == null) throw StateError('Supabase is not configured');
    await _client!.auth.resend(type: OtpType.signup, email: email);
  }

  String formatAuthError(Object error) {
    if (error is AuthException) {
      final lower = error.message.toLowerCase();
      if (lower.contains('email not confirmed')) {
        return 'Email is not confirmed yet. Check your inbox/spam, or disable "Confirm email" in Supabase Auth settings.';
      }
      if (lower.contains('rate limit') || lower.contains('over_email_send_rate_limit')) {
        return 'Supabase email rate limit reached (2/hour on default mailer). Turn off "Confirm email" or configure Custom SMTP in Supabase Dashboard.';
      }
      if (lower.contains('invalid login credentials')) {
        return 'Invalid email or password.';
      }
      return error.message;
    }
    return error.toString();
  }

  RealtimeChannel? subscribeToSharedTables(void Function() onChanged) {
    if (_client == null) return null;
    final channel = _client!.channel('foodbridge-app-sync');
    for (final table in ['donations', 'ngo_requests', 'rider_jobs']) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onChanged(),
      );
    }
    channel.subscribe();
    return channel;
  }

  void unsubscribeChannel(RealtimeChannel? channel) {
    if (_client == null || channel == null) return;
    _client!.removeChannel(channel);
  }

  Future<AuthResponse> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    if (_client == null) throw StateError('Supabase is not configured');
    return _client!.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse?> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    if (_client == null) return null;
    return _client!.auth
        .verifyOTP(email: email, token: token, type: OtpType.email);
  }

  Future<AuthResponse?> verifyOtp({
    required String phone,
    required String token,
  }) async {
    if (_client == null) return null;
    return await _client!.auth.verifyOTP(
      token: token,
      type: OtpType.sms,
      phone: phone,
    );
  }

  Future<void> signOut() async {
    if (_client == null) return;
    await _client!.auth.signOut();
  }

  Future<String> upsertProfile({
    required String role,
    String? phone,
    String? email,
    String? fullName,
  }) async {
    if (_client == null) throw StateError('Supabase is not configured');
    final user = _client!.auth.currentUser;
    if (user == null) throw StateError('No authenticated user');

    final existing = await _client!
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return existing['role'] as String;

    await _client!.from('profiles').insert({
      'id': user.id,
      'role': role,
      'phone': phone ?? user.phone,
      'email': email ?? user.email,
      'full_name': (fullName != null && fullName.trim().isNotEmpty)
          ? fullName.trim()
          : (user.email?.split('@').first ?? user.phone ?? 'FoodBridge user'),
    });
    return role;
  }

  Future<String?> fetchUserProfileRole() async {
    if (_client == null) return null;
    final user = _client!.auth.currentUser;
    if (user == null) return null;

    final row = await _client!
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    return row?['role'] as String?;
  }

  // ─────────────────────────────────────────────────────────
  // Admin approvals
  // ─────────────────────────────────────────────────────────

  /// Whether the signed-in account is listed as a FoodBridge admin.
  Future<bool> isAdmin() async {
    if (_client == null) return false;
    final result = await _client!.rpc('is_foodbridge_admin');
    return result == true;
  }

  /// NGO and rider accounts with their approval state. Admins only.
  Future<List<AdminAccount>> fetchAdminAccounts() async {
    if (_client == null) return [];
    final rows = await _client!.rpc('admin_list_accounts');
    return (rows as List)
        .map((row) =>
            AdminAccount.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  /// Approves (true) or revokes (false) an NGO or rider account. Admins only.
  Future<void> setAccountVerified(String userId, bool verified) async {
    if (_client == null) return;
    await _client!.rpc('admin_set_verified', params: {
      'p_user_id': userId,
      'p_verified': verified,
    });
  }

  /// Whether an admin has approved the signed-in account. Only NGO and rider
  /// accounts need approval. Returns null when it cannot be read (for example
  /// before the verification migration is applied).
  Future<bool?> fetchProfileVerified() async {
    if (_client == null) return null;
    final user = _client!.auth.currentUser;
    if (user == null) return null;
    final row = await _client!
        .from('profiles')
        .select('verified')
        .eq('id', user.id)
        .maybeSingle();
    return row?['verified'] as bool?;
  }

  // ─────────────────────────────────────────────────────────
  // Donations
  // ─────────────────────────────────────────────────────────

  Future<List<Donation>> fetchDonations() async {
    if (_client == null) return [];
    final rows = await _client!
        .from('donations')
        .select()
        .order('posted_at', ascending: false);
    return (rows as List)
        .map((row) => Donation.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> insertDonation(Donation donation) async {
    if (_client == null) return;
    final data = donation.toJson();
    if (currentUserId != null && data['user_id'] == null) {
      data['user_id'] = currentUserId;
    }
    await _client!.from('donations').insert(data);
  }

  // ─────────────────────────────────────────────────────────
  // NGO Requests
  // ─────────────────────────────────────────────────────────

  Future<List<NgoRequest>> fetchNgoRequests() async {
    if (_client == null) return [];
    final rows = await _client!
        .from('ngo_requests')
        .select()
        .order('created_at', ascending: false);
    return (rows as List)
        .map(
            (row) => NgoRequest.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> insertNgoRequest(NgoRequest request) async {
    if (_client == null) return;
    final data = request.toJson();
    if (currentUserId != null && data['user_id'] == null) {
      data['user_id'] = currentUserId;
    }
    await _client!.from('ngo_requests').insert(data);
  }

  /// Updates the caller's own NGO request. Returns false when the database
  /// rules rejected the change (no row was updated).
  Future<bool> updateNgoRequest(
      String requestId, Map<String, dynamic> changes) async {
    if (_client == null) return true;
    final updated = await _client!
        .from('ngo_requests')
        .update(changes)
        .eq('id', requestId)
        .select('id')
        .maybeSingle();
    return updated != null;
  }

  // ─────────────────────────────────────────────────────────
  // Rider Jobs
  // ─────────────────────────────────────────────────────────

  Future<List<RiderJob>> fetchRiderJobs() async {
    if (_client == null) return [];
    final rows = await _client!.from('rider_jobs').select().inFilter('status', [
      'available',
      'accepted',
      'going_to_pickup',
      'at_pickup',
      'in_transit',
      'at_dropoff',
      'delivered'
    ]).order('created_at', ascending: false);
    return (rows as List)
        .map((row) => RiderJob.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<bool> updateRiderJobStatus(String jobId, String status) async {
    if (_client == null) return true;
    final updateData = <String, dynamic>{'status': status};
    if (currentUserId != null && status == 'accepted') {
      updateData['assigned_rider_id'] = currentUserId;
    }
    final updated = await _client!
        .from('rider_jobs')
        .update(updateData)
        .eq('id', jobId)
        .select('id')
        .maybeSingle();
    return updated != null;
  }

  // ─────────────────────────────────────────────────────────
  // Atomic Matching & Job Creation
  // ─────────────────────────────────────────────────────────

  Future<String?> matchDonationAndCreateJob({
    required String donationId,
    required String requestId,
    required String foodQuantity,
    String pickupDistance = 'TBD',
    String dropDistance = 'TBD',
    String estTime = 'TBD',
    bool isUrgent = false,
  }) async {
    if (_client == null) return null;
    final res = await _client!.rpc('match_donation_request_and_create_job', params: {
      'p_donation_id': donationId,
      'p_request_id': requestId,
      'p_food_quantity': foodQuantity,
      'p_pickup_distance': pickupDistance,
      'p_drop_distance': dropDistance,
      'p_est_time': estTime,
      'p_is_urgent': isUrgent,
    });
    return res as String?;
  }

  void logRemoteError(Object error, StackTrace stackTrace) {
    debugPrint('Supabase request failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
