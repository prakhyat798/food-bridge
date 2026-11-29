import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../shared/widgets/notifications_sheet.dart';
import '../admin/admin_entry_button.dart';
import 'widgets/edit_request_sheet.dart';
import '../shared/widgets/verification_banner.dart';

class NgoHomeScreen extends ConsumerStatefulWidget {
  const NgoHomeScreen({super.key});

  @override
  ConsumerState<NgoHomeScreen> createState() => _NgoHomeScreenState();
}

class _NgoHomeScreenState extends ConsumerState<NgoHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        actions: [
          const AdminEntryButton(),
          IconButton(
            icon: const Icon(LucideIcons.bell),
            onPressed: () => NotificationsSheet.show(context, role: 'ngo'),
          ),
        ],
      ),
      body: Column(
        children: [
          const VerificationBanner(),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: _currentIndex == 0 || _currentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () {
                if (blockIfUnverified(context, ref)) return;
                context.push('/ngo/create-request');
              },
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.edit3),
              label: const Text('Request Food'),
              elevation: 4,
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accent.withOpacity(0.15),
        destinations: const [
          NavigationDestination(icon: Icon(LucideIcons.home), label: 'Home'),
          NavigationDestination(
              icon: Icon(LucideIcons.fileText), label: 'Requests'),
          NavigationDestination(
              icon: Icon(LucideIcons.heart), label: 'Donations'),
          NavigationDestination(
              icon: Icon(LucideIcons.activity), label: 'Impact'),
          NavigationDestination(icon: Icon(LucideIcons.user), label: 'Profile'),
        ],
      ),
    );
  }

  String _getTitle() {
    switch (_currentIndex) {
      case 0:
        return 'FoodBridge';
      case 1:
        return 'My Requests';
      case 2:
        return 'Incoming Donations';
      case 3:
        return 'Impact';
      case 4:
        return 'Profile';
      default:
        return 'FoodBridge';
    }
  }

  Widget _buildBody() {
    switch (_currentIndex) {
      case 0:
        return const _NgoDashboardHome();
      case 1:
        return const _NgoRequestsTab();
      case 2:
        return const _NgoDonationsTab();
      case 3:
        return const _NgoImpactTab();
      case 4:
        return const _NgoProfileTab();
      default:
        return const _NgoDashboardHome();
    }
  }
}

// ────────── Home Tab ──────────
class _NgoDashboardHome extends ConsumerWidget {
  const _NgoDashboardHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(ngoOwnRequestsProvider);
    final openCount = requests.where((r) => r.status == 'open').length;
    final matchedCount = requests.where((r) => r.status == 'matched').length;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
            child: _buildWelcomeCard(context, openCount, matchedCount,
                requests.isEmpty ? 'Your NGO' : requests.first.ngoName)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Text('Active Requests',
                style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => _NgoRequestTile(request: requests[i]),
            childCount: requests.length,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildWelcomeCard(
      BuildContext context, int open, int matched, String ngoName) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.accent, Color(0xFF059669)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle),
                child: const Icon(LucideIcons.building,
                    color: Colors.white, size: 20),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('🏠 NGO',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(ngoName,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              _statPill(
                  context, '$open', 'Open Requests', LucideIcons.fileText),
              const SizedBox(width: 12),
              _statPill(
                  context, '$matched', 'Matched', LucideIcons.checkCircle),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(
      BuildContext context, String value, String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

// ────────── Requests Tab ──────────
class _NgoRequestsTab extends ConsumerWidget {
  const _NgoRequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(ngoOwnRequestsProvider);
    if (requests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.fileText,
                size: 56, color: AppColors.textDisabled.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text('No requests yet',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Text('Tap "Request Food" to post a need.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: requests.length,
      itemBuilder: (context, i) => _NgoRequestTile(request: requests[i]),
    );
  }
}

class _NgoRequestTile extends ConsumerWidget {
  final NgoRequest request;
  const _NgoRequestTile({required this.request});

  Future<void> _confirmFulfilled(BuildContext context, WidgetRef ref) async {
    if (blockIfUnverified(context, ref)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark as fulfilled?'),
        content: const Text(
            'Donors will no longer see this request. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Mark fulfilled'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final saved =
        await ref.read(ngoRequestsProvider.notifier).markFulfilled(request);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(saved
          ? 'Request marked as fulfilled.'
          : 'Could not update the request. Please try again.'),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urgencyColor = request.urgency == 'High'
        ? AppColors.urgent
        : request.urgency == 'Normal'
            ? AppColors.warning
            : AppColors.accent;

    final statusColor = switch (request.status) {
      'matched' => AppColors.accent,
      'fulfilled' => AppColors.textSecondary,
      _ => AppColors.primary,
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: urgencyColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: urgencyColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    '${request.urgency} Urgency',
                    style: TextStyle(
                        color: urgencyColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    request.status.toUpperCase(),
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(request.category,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(LucideIcons.users,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text('${request.peopleCount} people',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(width: 16),
                const Icon(LucideIcons.clock,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(request.requiredBy,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            if (request.status != 'fulfilled') ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              Row(
                children: [
                  // Details can only be changed while nobody has matched yet.
                  if (request.status == 'open')
                    TextButton.icon(
                      onPressed: () {
                        if (blockIfUnverified(context, ref)) return;
                        showEditRequestSheet(context, request);
                      },
                      icon: const Icon(LucideIcons.edit2, size: 16),
                      label: const Text('Edit'),
                    ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _confirmFulfilled(context, ref),
                    icon: const Icon(LucideIcons.checkCircle, size: 16),
                    label: const Text('Mark fulfilled'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ────────── Donations Tab ──────────
class _NgoDonationsTab extends ConsumerWidget {
  const _NgoDonationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matched = ref.watch(ngoIncomingDonationsProvider);
    final available = ref.watch(ngoAvailableDonationsProvider);
    if (matched.isEmpty && available.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(donationsProvider.notifier).refresh(),
        child: ListView(
          children: const [
            SizedBox(height: 120),
            Center(
              child: Text('No donations matched or available yet.'),
            ),
          ],
        ),
      );
    }

    final items = <_NgoDonationSectionItem>[
      if (matched.isNotEmpty) ...[
        const _NgoDonationSectionItem.header('Matched to Your NGO'),
        ...matched.map((d) => _NgoDonationSectionItem.donation(d)),
      ],
      if (available.isNotEmpty) ...[
        const _NgoDonationSectionItem.header('Available Donations (App & Website)'),
        ...available.map((d) => _NgoDonationSectionItem.donation(d)),
      ],
    ];

    return RefreshIndicator(
      onRefresh: () => ref.read(donationsProvider.notifier).refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final item = items[i];
          if (item.header != null) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text(item.header!,
                  style: Theme.of(context).textTheme.titleMedium),
            );
          }
          final d = item.donation!;
          final color = d.status == DonationStatus.delivered
              ? AppColors.accent
              : AppColors.primary;
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(LucideIcons.packageCheck, color: color),
              ),
              title: Text(d.foodName,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontSize: 15)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${d.quantity} ${d.unit} · ${d.servings} servings',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              trailing: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  d.status.name.toUpperCase(),
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NgoDonationSectionItem {
  final String? header;
  final Donation? donation;
  const _NgoDonationSectionItem.header(this.header) : donation = null;
  const _NgoDonationSectionItem.donation(this.donation) : header = null;
}

// ────────── Impact Tab ──────────
class _NgoImpactTab extends ConsumerWidget {
  const _NgoImpactTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(ngoOwnRequestsProvider);
    final donations = ref.watch(ngoIncomingDonationsProvider);
    final openCount =
        requests.where((request) => request.status == 'open').length;
    final delivered = donations
        .where((donation) => donation.status == DonationStatus.delivered)
        .toList();
    final mealsDelivered =
        delivered.fold<int>(0, (total, donation) => total + donation.servings);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.accent, Color(0xFF059669)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.globe, color: Colors.white, size: 32),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total Impact',
                        style: TextStyle(color: Colors.white70, fontSize: 13)),
                    Text('$mealsDelivered Meals Delivered',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Stats Overview', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                  child: _buildStatCard(
                      context,
                      '$openCount',
                      'Active Requests',
                      LucideIcons.fileText,
                      AppColors.primary)),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildStatCard(
                      context,
                      '${donations.length}',
                      'Matched Donations',
                      LucideIcons.heart,
                      AppColors.urgent)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _buildStatCard(context, '${delivered.length}',
                      'Deliveries Done', LucideIcons.bike, AppColors.warning)),
              const SizedBox(width: 12),
              Expanded(
                  child: _buildStatCard(context, '$mealsDelivered',
                      'Meals Delivered', LucideIcons.star, AppColors.accent)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String value, String label,
      IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 22)),
          const SizedBox(height: 4),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ────────── Profile Tab ──────────
class _NgoProfileTab extends ConsumerWidget {
  const _NgoProfileTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(ngoOwnRequestsProvider);
    final account = ref.watch(authProvider);
    final ngoName = requests.isEmpty ? 'Your NGO' : requests.first.ngoName;
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.accent, Color(0xFF059669)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withOpacity(0.4), width: 2),
                  ),
                  child: const Icon(LucideIcons.building,
                      color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text(ngoName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                    'NGO · ${account.email ?? account.phone ?? 'Demo account'}',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Food Rescue Partner',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
          _buildTile(context, LucideIcons.fileText, 'Organization Details',
              'Update info & documents'),
          _buildTile(context, LucideIcons.mapPin, 'Service Area',
              'Manage coverage zones'),
          _buildTile(context, LucideIcons.bell, 'Notifications',
              'Manage alerts & reminders'),
          _buildTile(context, LucideIcons.shield, 'Verification',
              'Compliance & certificates'),
          _buildTile(context, LucideIcons.helpCircle, 'Help & Support',
              'FAQs and contact'),
          const Divider(height: 1),
          _buildTile(
            context,
            LucideIcons.logOut,
            'Sign Out',
            'Log out of FoodBridge',
            color: AppColors.urgent,
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Sign Out'),
                  content: const Text('Are you sure you want to sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Sign Out'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              await ref.read(authProvider.notifier).signOut();
              if (context.mounted) context.go('/login');
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildTile(
      BuildContext context, IconData icon, String title, String subtitle,
      {Color? color, VoidCallback? onTap}) {
    final tileColor = color ?? AppColors.textPrimary;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: tileColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: tileColor, size: 20),
      ),
      title: Text(title,
          style: TextStyle(fontWeight: FontWeight.w600, color: tileColor)),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      trailing: onTap == null
          ? const Text('Planned',
              style: TextStyle(color: AppColors.textDisabled, fontSize: 12))
          : const Icon(LucideIcons.chevronRight,
              color: AppColors.textDisabled, size: 18),
      onTap: onTap,
    );
  }
}
