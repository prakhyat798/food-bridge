import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';

const verificationPendingMessage =
    'Your account is waiting for admin approval. You can look around, '
    'but posting requests and accepting deliveries unlock once it is verified.';

/// Returns true (and explains why) when the signed-in NGO or rider still needs
/// admin approval. Use it to guard actions before calling the database.
bool blockIfUnverified(BuildContext context, WidgetRef ref) {
  if (!ref.read(authProvider).needsVerification) return false;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text(verificationPendingMessage)),
  );
  return true;
}

/// Shown at the top of the NGO and rider screens until the account is approved.
class VerificationBanner extends ConsumerStatefulWidget {
  const VerificationBanner({super.key});

  @override
  ConsumerState<VerificationBanner> createState() => _VerificationBannerState();
}

class _VerificationBannerState extends ConsumerState<VerificationBanner> {
  bool _checking = false;

  Future<void> _checkAgain() async {
    setState(() => _checking = true);
    final approved =
        await ref.read(authProvider.notifier).refreshVerification();
    if (!mounted) return;
    setState(() => _checking = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(approved
          ? 'Your account is verified. Welcome aboard!'
          : 'Still waiting for approval.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final needs =
        ref.watch(authProvider.select((session) => session.needsVerification));
    if (!needs) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.shield, color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Awaiting verification',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(verificationPendingMessage,
                    style: Theme.of(context).textTheme.bodySmall),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _checking ? null : _checkAgain,
                    child: Text(_checking ? 'Checking…' : 'Check again'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
