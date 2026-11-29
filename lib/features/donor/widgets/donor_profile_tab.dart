import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/providers/app_providers.dart';

class DonorProfileTab extends ConsumerWidget {
  const DonorProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authSession = ref.watch(authProvider);
    final donations = ref.watch(donorDonationsProvider);
    final accountDisplay =
        authSession.email ?? authSession.phone ?? 'Demo account';
    final delivered = donations
        .where((donation) => donation.status == DonationStatus.delivered)
        .length;
    final servings =
        donations.fold<int>(0, (total, donation) => total + donation.servings);

    return SingleChildScrollView(
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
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
                  child: const Icon(LucideIcons.user,
                      color: Colors.white, size: 36),
                ),
                const SizedBox(height: 16),
                Text(
                  authSession.fullName ?? 'FoodBridge Donor',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Donor · $accountDisplay',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.award, color: Colors.amber, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Food Rescue Contributor',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Impact Quick Stats
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                _buildStat(context, '${donations.length}', 'Donations',
                    AppColors.primary),
                Container(width: 1, height: 40, color: AppColors.border),
                _buildStat(
                    context, '$delivered', 'Delivered', AppColors.accent),
                Container(width: 1, height: 40, color: AppColors.border),
                _buildStat(
                    context, '$servings', 'Meals Listed', AppColors.warning),
              ],
            ),
          ),

          const Divider(height: 1),

          // Settings tiles
          _buildTile(context, LucideIcons.user, 'Edit Profile',
              'Update personal info'),
          _buildTile(context, LucideIcons.mapPin, 'Saved Addresses',
              'Manage pickup locations'),
          _buildTile(
              context, LucideIcons.bell, 'Notifications', 'Manage alerts'),
          _buildTile(context, LucideIcons.shield, 'Privacy & Safety',
              'Data and security'),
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
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign Out'),
                  content: const Text('Are you sure you want to sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Sign Out',
                          style: TextStyle(color: AppColors.error)),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(authProvider.notifier).signOut();
                if (context.mounted) {
                  context.go('/login');
                }
              }
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStat(
      BuildContext context, String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 18)),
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
          borderRadius: BorderRadius.circular(10),
        ),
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
