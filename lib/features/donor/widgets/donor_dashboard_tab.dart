import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/providers/app_providers.dart';

class DonorDashboardTab extends ConsumerWidget {
  const DonorDashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donations = ref.watch(donorDonationsProvider);
    final allDonations = ref.watch(donationsProvider);
    final myIds = donations.map((d) => d.id).toSet();
    final sharedDonations =
        allDonations.where((d) => !myIds.contains(d.id)).toList();
    final activeDonationList =
        donations.where((d) => d.status == DonationStatus.inTransit).toList();
    final activeDonation =
        activeDonationList.isNotEmpty ? activeDonationList.first : null;

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(donationsProvider.notifier).refresh();
        await ref.read(ngoRequestsProvider.notifier).refresh();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _buildGreetingCard(context),
          ),
          if (activeDonation != null)
            SliverToBoxAdapter(
              child: _buildActiveDonationBanner(context, activeDonation),
            ),
          SliverToBoxAdapter(
            child: _buildStatsRow(context, donations),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Text('Recent Donations',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh live sync',
                    icon: const Icon(LucideIcons.refreshCw, size: 18),
                    onPressed: () {
                      ref.read(donationsProvider.notifier).refresh();
                      ref.read(ngoRequestsProvider.notifier).refresh();
                    },
                  ),
                ],
              ),
            ),
          ),
          donations.isEmpty
              ? const SliverToBoxAdapter(child: _EmptyDonationsState())
              : SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _DonationTile(donation: donations[index]),
                    childCount: donations.length,
                  ),
                ),
          if (sharedDonations.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              sliver: SliverToBoxAdapter(
                child: Text('Shared Network Activity (App & Website)',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) =>
                    _DonationTile(donation: sharedDonations[index]),
                childCount: sharedDonations.length,
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildGreetingCard(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good Morning'
        : hour < 17
            ? 'Good Afternoon'
            : 'Good Evening';
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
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
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.heart,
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
                child: const Text(
                  '🌱 Donor',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '$greeting! 👋',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 4),
          const Text(
            'Every meal saved\nmakes a difference.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDonationBanner(BuildContext context, Donation donation) {
    return GestureDetector(
      onTap: () => context.push('/donor/track-donation', extra: donation),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.accent.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: AppColors.accent.withOpacity(0.4), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.accent.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.bike,
                  color: AppColors.accent, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rider on the way!',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    donation.foodName,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight,
                color: AppColors.accent, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, List<Donation> donations) {
    final delivered =
        donations.where((d) => d.status == DonationStatus.delivered).length;
    final totalServings = donations.fold<int>(0, (sum, d) => sum + d.servings);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Row(
        children: [
          _buildStatChip(context, '${donations.length}', 'Donations',
              LucideIcons.packageCheck, AppColors.primary),
          const SizedBox(width: 12),
          _buildStatChip(context, '$delivered', 'Delivered',
              LucideIcons.checkCircle, AppColors.accent),
          const SizedBox(width: 12),
          _buildStatChip(context, '$totalServings', 'Meals',
              LucideIcons.utensils, AppColors.warning),
        ],
      ),
    );
  }

  Widget _buildStatChip(BuildContext context, String value, String label,
      IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 18)),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

class _EmptyDonationsState extends StatelessWidget {
  const _EmptyDonationsState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 32),
      child: Column(
        children: [
          Icon(LucideIcons.packagePlus,
              size: 56, color: AppColors.textDisabled.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text('No donations yet',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Text(
            'Tap "Donate Food" to rescue surplus food and connect with NGOs nearby.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DonationTile extends StatelessWidget {
  final Donation donation;
  const _DonationTile({required this.donation});

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(donation.status);
    final statusLabel = _statusLabel(donation.status);
    final timeAgo = _timeAgo(donation.postedAt);
    final unit = donation.quantity == '1'
        ? {
              'items': 'item',
              'boxes': 'box',
              'servings': 'serving'
            }[donation.unit] ??
            donation.unit
        : donation.unit;
    final servingLabel = donation.servings == 1 ? 'serving' : 'servings';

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
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const Spacer(),
                Text(timeAgo,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textDisabled)),
              ],
            ),
            const SizedBox(height: 12),
            Text(donation.foodName,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${donation.quantity} $unit · ${donation.servings} $servingLabel · ${donation.category}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            if (donation.matchedNgo != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(LucideIcons.building,
                      size: 14, color: AppColors.accent),
                  const SizedBox(width: 6),
                  Text(
                    donation.matchedNgo!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.accent, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _statusColor(DonationStatus status) {
    switch (status) {
      case DonationStatus.pending:
        return AppColors.warning;
      case DonationStatus.matched:
        return AppColors.info;
      case DonationStatus.inTransit:
        return AppColors.primary;
      case DonationStatus.delivered:
        return AppColors.accent;
    }
  }

  String _statusLabel(DonationStatus status) {
    switch (status) {
      case DonationStatus.pending:
        return 'PENDING';
      case DonationStatus.matched:
        return 'MATCHED';
      case DonationStatus.inTransit:
        return 'IN TRANSIT';
      case DonationStatus.delivered:
        return 'DELIVERED';
    }
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
