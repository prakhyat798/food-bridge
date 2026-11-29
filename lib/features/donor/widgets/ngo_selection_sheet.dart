import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../models/donation_draft.dart';

class NgoSelectionSheet extends ConsumerWidget {
  const NgoSelectionSheet({super.key, required this.draft});

  final DonationDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 24),
            Text('Select Destination',
                style: Theme.of(context).textTheme.displayMedium),
            const SizedBox(height: 8),
            Text(
              '${draft.foodName} · ${draft.servings} servings',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            _buildOptionCard(
              context,
              title: 'Smart Match',
              description:
                  'Use open NGO requests from Supabase to find the best current destination.',
              icon: LucideIcons.sparkles,
              iconColor: AppColors.primary,
              isRecommended: true,
              onTap: () => _showRequestPicker(context, ref, limit: 3),
            ),
            const SizedBox(height: 16),
            _buildOptionCard(
              context,
              title: 'Select NGO',
              description: 'Choose from all currently open NGO requests.',
              icon: LucideIcons.search,
              iconColor: AppColors.info,
              onTap: () => _showRequestPicker(context, ref),
            ),
            const SizedBox(height: 16),
            _buildOptionCard(
              context,
              title: 'Public Donation',
              description:
                  'Make this donation available to any suitable NGO nearby.',
              icon: LucideIcons.globe,
              iconColor: AppColors.accent,
              onTap: () {
                final notifier = ref.read(donationsProvider.notifier);
                final userId = ref.read(authProvider).userId;
                final pageContext = Navigator.of(context).context;
                Navigator.pop(context);
                _confirmDonation(pageContext, notifier, userId, null);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showRequestPicker(BuildContext context, WidgetRef ref, {int? limit}) {
    final pageContext = Navigator.of(context).context;
    final requests = ref
        .read(ngoRequestsProvider)
        .where((request) => request.status.toLowerCase() == 'open')
        .take(limit ?? 100)
        .toList();
    final notifier = ref.read(donationsProvider.notifier);
    final userId = ref.read(authProvider).userId;

    Navigator.pop(context);
    if (requests.isEmpty) {
      ScaffoldMessenger.of(pageContext).showSnackBar(
        const SnackBar(
            content: Text(
                'No open NGO requests are available yet. Try Public Donation.')),
      );
      return;
    }

    showDialog<void>(
      context: pageContext,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose an NGO request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: requests.map((request) {
            return _ngoMatchTile(
              dialogContext,
              request.ngoName,
              '${request.peopleCount} people · ${request.distance.toStringAsFixed(1)} km',
              _colorForRequest(request),
              () {
                Navigator.pop(dialogContext);
                _confirmDonation(pageContext, notifier, userId, request);
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
        ],
      ),
    );
  }

  Color _colorForRequest(NgoRequest request) {
    switch (request.urgency) {
      case 'High':
        return AppColors.urgent;
      case 'Low':
        return AppColors.warning;
      default:
        return AppColors.accent;
    }
  }

  Widget _ngoMatchTile(
    BuildContext context,
    String name,
    String meta,
    Color color,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8)),
        child: Icon(LucideIcons.building, color: color, size: 20),
      ),
      title: Text(name,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(meta,
          style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant)),
      trailing: const Icon(LucideIcons.chevronRight,
          size: 16, color: AppColors.textDisabled),
    );
  }

  Future<void> _confirmDonation(BuildContext context,
      DonationsNotifier notifier, String? userId, NgoRequest? request) async {
    final donation = Donation(
      id: generateUniqueId('d'),
      userId: userId,
      foodName: draft.foodName,
      category: draft.category,
      quantity: draft.quantity,
      unit: draft.unit,
      servings: draft.servings,
      condition: draft.condition,
      isUrgent: draft.isUrgent,
      postedAt: DateTime.now(),
      status: DonationStatus.pending,
    );

    final saved = await notifier.addDonation(donation);
    if (!context.mounted) return;

    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not save the donation. Please try again.')),
      );
      return;
    }

    if (request != null) {
      final matched = await notifier.matchDonation(
        donation,
        request,
        '${draft.quantity} ${draft.unit} · ${draft.servings} servings',
      );
      if (!context.mounted) return;
      if (!matched) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Donation saved as pending; matching failed. Please try later.'),
        ));
        context.go('/donor/home');
        return;
      }
    }

    final message = request == null
        ? 'Donation listed publicly in Supabase.'
        : 'Donation matched to ${request.ngoName} and saved.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✅ $message'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.accent,
        duration: const Duration(seconds: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    context.go('/donor/home');
  }

  Widget _buildOptionCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
    bool isRecommended = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isRecommended
              ? iconColor.withOpacity(0.05)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isRecommended ? iconColor.withOpacity(0.3) : AppColors.border,
            width: isRecommended ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(title,
                              style: Theme.of(context).textTheme.titleLarge)),
                      if (isRecommended)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: iconColor,
                              borderRadius: BorderRadius.circular(8)),
                          child: const Text(
                            'RECOMMENDED',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
