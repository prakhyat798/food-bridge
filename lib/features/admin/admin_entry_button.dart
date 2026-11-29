import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// App bar button that opens the approval screen. Shown to admins only.
class AdminEntryButton extends ConsumerWidget {
  const AdminEntryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(authProvider.select((s) => s.isAdmin));
    if (!isAdmin) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(LucideIcons.shield),
      tooltip: 'Account approvals',
      onPressed: () => context.push('/admin'),
    );
  }
}
