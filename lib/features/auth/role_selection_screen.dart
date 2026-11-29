import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../../core/config/supabase_config.dart';

class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  Future<void> _handleRoleSelect(
    BuildContext context,
    WidgetRef ref,
    String role,
  ) async {
    final authState = ref.read(authProvider);
    if (authState.isLoggedIn) {
      await ref.read(authProvider.notifier).setRole(role);
      if (context.mounted) {
        if (role == 'donor') {
          context.go('/donor/home');
        } else if (role == 'ngo') {
          context.go('/ngo/home');
        } else {
          context.go('/rider/home');
        }
      }
    } else {
      if (context.mounted) {
        context.go(
            SupabaseConfig.isDemo ? '/login?role=$role' : '/signup?role=$role');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How would you like to join?',
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(height: 8),
              Text(
                SupabaseConfig.isDemo
                    ? 'Choose a role to preview the FoodBridge demo.'
                    : 'Choose your primary role on FoodBridge. Next, create your account.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 32),
              Expanded(
                child: ListView(
                  children: [
                    _RoleCard(
                      title: 'Donor',
                      description:
                          'I have surplus food to donate from a household, event, or business.',
                      icon: LucideIcons.heart,
                      color: AppColors.primary,
                      onTap: () => _handleRoleSelect(context, ref, 'donor'),
                    ),
                    const SizedBox(height: 16),
                    _RoleCard(
                      title: 'NGO',
                      description:
                          'I represent an organization that distributes food to people in need.',
                      icon: LucideIcons.home,
                      color: AppColors.accent,
                      onTap: () => _handleRoleSelect(context, ref, 'ngo'),
                    ),
                    const SizedBox(height: 16),
                    _RoleCard(
                      title: 'Rider',
                      description:
                          'I want to help rescue food by transporting it from donors to NGOs.',
                      icon: LucideIcons.bike,
                      color: AppColors.warning,
                      onTap: () => _handleRoleSelect(context, ref, 'rider'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(LucideIcons.chevronRight,
                  color: AppColors.textDisabled),
            ],
          ),
        ),
      ),
    );
  }
}
