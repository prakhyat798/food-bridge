import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/data/admin_account.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';

final adminAccountsProvider =
    FutureProvider.autoDispose<List<AdminAccount>>((ref) {
  return ref.watch(foodBridgeRepositoryProvider).fetchAdminAccounts();
});

/// Lets admins approve or revoke NGO and rider accounts.
class AdminApprovalsScreen extends ConsumerStatefulWidget {
  const AdminApprovalsScreen({super.key});

  @override
  ConsumerState<AdminApprovalsScreen> createState() =>
      _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends ConsumerState<AdminApprovalsScreen> {
  bool _showApproved = false;
  final _busy = <String>{};

  Future<void> _setVerified(AdminAccount account, bool verified) async {
    if (!verified) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Revoke approval?'),
          content: Text(
              '${account.displayName} will no longer be able to '
              '${account.role == 'ngo' ? 'post requests or receive donations' : 'accept or deliver jobs'} '
              'until approved again.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.urgent),
              child: const Text('Revoke access'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _busy.add(account.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(foodBridgeRepositoryProvider)
          .setAccountVerified(account.id, verified);
      ref.invalidate(adminAccountsProvider);
      messenger.showSnackBar(SnackBar(
        content: Text(verified
            ? '${account.displayName} is approved.'
            : 'Approval revoked for ${account.displayName}.'),
      ));
    } catch (error, stackTrace) {
      ref.read(foodBridgeRepositoryProvider).logRemoteError(error, stackTrace);
      messenger.showSnackBar(const SnackBar(
          content: Text('Could not update this account. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy.remove(account.id));
    }
  }

  String _errorText(Object error) {
    final text = error.toString();
    if (text.contains('Only admins')) {
      return 'This account is not an admin.';
    }
    if (text.contains('admin_list_accounts') || text.contains('PGRST202')) {
      return 'The admin migration has not been applied to the database yet.';
    }
    return 'Could not load accounts. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(adminAccountsProvider);
    final accounts = accountsAsync.valueOrNull ?? const <AdminAccount>[];
    final pendingCount = accounts.where((a) => !a.verified).length;
    final approvedCount = accounts.length - pendingCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account approvals'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.refreshCw),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(adminAccountsProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                    value: false, label: Text('Pending · $pendingCount')),
                ButtonSegment(
                    value: true, label: Text('Approved · $approvedCount')),
              ],
              selected: {_showApproved},
              onSelectionChanged: (value) =>
                  setState(() => _showApproved = value.first),
            ),
          ),
          Expanded(
            child: accountsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _Message(
                icon: LucideIcons.alertTriangle,
                text: _errorText(error),
                actionLabel: 'Try again',
                onAction: () => ref.invalidate(adminAccountsProvider),
              ),
              data: (all) {
                final shown =
                    all.where((a) => a.verified == _showApproved).toList();
                if (shown.isEmpty) {
                  return _Message(
                    icon: _showApproved ? LucideIcons.users : LucideIcons.checkCircle,
                    text: _showApproved
                        ? 'No approved accounts yet.'
                        : 'No accounts waiting for approval.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(adminAccountsProvider.future),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _AccountCard(
                      account: shown[i],
                      busy: _busy.contains(shown[i].id),
                      onApprove: () => _setVerified(shown[i], true),
                      onRevoke: () => _setVerified(shown[i], false),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.busy,
    required this.onApprove,
    required this.onRevoke,
  });

  final AdminAccount account;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final roleColor =
        account.role == 'ngo' ? AppColors.accent : AppColors.warning;
    final details = [
      if (account.organizationName?.trim().isNotEmpty ?? false)
        account.organizationName!.trim(),
      if (account.createdAt != null)
        'Joined ${DateFormat.yMMMd().format(account.createdAt!.toLocal())}',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(account.displayName,
                            style: textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: roleColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(account.roleLabel,
                            style: TextStyle(
                                color: roleColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  if (account.email != null) ...[
                    const SizedBox(height: 4),
                    Text(account.email!,
                        style: textTheme.bodySmall
                            ?.copyWith(color: AppColors.textSecondary)),
                  ],
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(details, style: textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (busy)
              const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2))
            else if (account.verified)
              OutlinedButton(onPressed: onRevoke, child: const Text('Revoke'))
            else
              ElevatedButton(
                onPressed: onApprove,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Approve'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textDisabled),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
