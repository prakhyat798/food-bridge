import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bouncing_button.dart';
import '../../core/providers/app_providers.dart';
import '../../core/config/supabase_config.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.initialRole = 'donor'});

  final String initialRole;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identityController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  late String _selectedRole; // 'donor', 'ngo', 'rider'
  bool _otpSent = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedRole = {'donor', 'ngo', 'rider'}.contains(widget.initialRole)
        ? widget.initialRole
        : 'donor';
  }

  @override
  void dispose() {
    _identityController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _emailAuth() async {
    final email = _identityController.text.trim();
    final password = _passwordController.text;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('Enter a valid email and a password of at least 6 characters'),
      ));
      return;
    }
    setState(() => _isLoading = true);
    final auth = ref.read(authProvider.notifier);
    final success = await auth.loginWithEmailPassword(
        email: email, password: password, role: _selectedRole);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (!success) {
      final errMsg = auth.lastAuthError ??
          'Email sign-in failed. Check your details or confirm your email.';
      final needsConfirm = errMsg.toLowerCase().contains('not confirmed');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(errMsg),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 6),
        action: needsConfirm
            ? SnackBarAction(
                label: 'Resend',
                textColor: Colors.white,
                onPressed: () async {
                  final resent = await auth.resendConfirmationEmail(email);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(resent
                        ? 'Confirmation email resent to $email'
                        : (auth.lastAuthError ?? 'Could not resend email.')),
                  ));
                },
              )
            : null,
      ));
      return;
    }
    final session = ref.read(authProvider);
    if (!session.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('Check your email to confirm your account, then sign in.'),
      ));
      return;
    }
    if (session.role == 'ngo') {
      context.go('/ngo/home');
    } else if (session.role == 'rider') {
      context.go('/rider/home');
    } else {
      context.go('/donor/home');
    }
  }

  Future<void> _sendOtp() async {
    final identity = _identityController.text.trim();
    final valid = SupabaseConfig.isDemo
        ? identity.replaceAll(RegExp(r'\D'), '').length == 10
        : RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(identity);
    if (!valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(SupabaseConfig.isDemo
                ? 'Enter a valid 10-digit phone number'
                : 'Enter a valid email address')),
      );
      return;
    }

    setState(() => _isLoading = true);
    final auth = ref.read(authProvider.notifier);
    final success = SupabaseConfig.isDemo
        ? await auth.sendOtp(identity)
        : await auth.sendEmailOtp(identity);
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _otpSent = success;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (SupabaseConfig.isDemo
                  ? 'Demo mode: enter 1234 to continue'
                  : 'Verification code sent to $identity')
              : (auth.lastAuthError ?? 'Failed to send OTP. Please try again.'),
        ),
        backgroundColor: success ? AppColors.accent : AppColors.error,
        duration: Duration(seconds: success ? 4 : 6),
      ),
    );
  }

  Future<void> _verifyAndLogin() async {
    final otp = _otpController.text.trim();
    final identity = _identityController.text.trim();
    const requiredLength = SupabaseConfig.isDemo ? 4 : 6;
    if (otp.length < requiredLength) {
      const message = SupabaseConfig.isDemo
          ? 'Please enter the 4-digit code'
          : 'Please enter the 6-digit code';
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(message)),
      );
      return;
    }

    setState(() => _isLoading = true);
    final auth = ref.read(authProvider.notifier);
    final success = SupabaseConfig.isDemo
        ? await auth.verifyAndLogin(
            phone: identity, otp: otp, role: _selectedRole)
        : await auth.verifyEmailAndLogin(
            email: identity, otp: otp, role: _selectedRole);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      final assignedRole = ref.read(authProvider).role;
      if (assignedRole == 'donor') {
        context.go('/donor/home');
      } else if (assignedRole == 'ngo') {
        context.go('/ngo/home');
      } else {
        context.go('/rider/home');
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              auth.lastAuthError ?? 'Invalid verification code. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/onboarding'),
        ),
        title: const Text('Sign In'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Text('Welcome Back 👋',
                  style: Theme.of(context).textTheme.displayLarge),
              const SizedBox(height: 8),
              Text(
                SupabaseConfig.isDemo
                    ? 'Sign in to continue rescuing surplus food and supporting your community.'
                    : 'Use your email to sign in. The same account shares data with the FoodBridge website.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 32),

              if (SupabaseConfig.isDemo)
                const Text('DEMO MODE · Sample data · Code 1234',
                    style: TextStyle(color: AppColors.warning)),

              // Role selector
              Text('Select Account Role',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(
                children: [
                  _roleChip('donor', 'Donor', LucideIcons.heartHandshake,
                      AppColors.primary),
                  const SizedBox(width: 10),
                  _roleChip(
                      'ngo', 'NGO', LucideIcons.building, AppColors.accent),
                  const SizedBox(width: 10),
                  _roleChip(
                      'rider', 'Rider', LucideIcons.bike, AppColors.warning),
                ],
              ),
              const SizedBox(height: 32),

              // Showcase mode uses its local code; live mode uses Supabase email auth.
              Text(SupabaseConfig.isDemo ? 'Mobile Number' : 'Email Address',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              TextFormField(
                controller: _identityController,
                keyboardType: SupabaseConfig.isDemo
                    ? TextInputType.phone
                    : TextInputType.emailAddress,
                maxLength: SupabaseConfig.isDemo ? 10 : null,
                decoration: InputDecoration(
                  prefixIcon: SupabaseConfig.isDemo
                      ? const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Text(
                            '+91',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        )
                      : null,
                  prefixIconConstraints: SupabaseConfig.isDemo
                      ? const BoxConstraints(minWidth: 0, minHeight: 0)
                      : null,
                  hintText:
                      SupabaseConfig.isDemo ? '98765 43210' : 'you@example.com',
                  counterText: SupabaseConfig.isDemo ? '' : null,
                  suffixIcon: _otpSent
                      ? IconButton(
                          icon: const Icon(LucideIcons.edit2, size: 18),
                          onPressed: () => setState(() => _otpSent = false),
                        )
                      : null,
                ),
                enabled: !_otpSent,
              ),

              if (!SupabaseConfig.isDemo) ...[
                const SizedBox(height: 20),
                Text('Password', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(hintText: 'At least 6 characters'),
                ),
              ],

              if (SupabaseConfig.isDemo && _otpSent) ...[
                const SizedBox(height: 24),
                Text('Enter ${SupabaseConfig.isDemo ? 4 : 6}-Digit Code',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: SupabaseConfig.isDemo ? 4 : 6,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24,
                      letterSpacing: 8,
                      fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    hintText: SupabaseConfig.isDemo ? '1234' : '000000',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _sendOtp,
                    child: const Text('Resend Code'),
                  ),
                ),
              ],

              const SizedBox(height: 32),

              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : PrimaryBouncingButton(
                      text: _otpSent
                          ? 'Verify & Continue'
                          : (SupabaseConfig.isDemo
                              ? 'Get Verification Code'
                              : 'Sign In'),
                      onPressed: SupabaseConfig.isDemo
                          ? (_otpSent ? _verifyAndLogin : _sendOtp)
                          : _emailAuth,
                    ),

              if (!SupabaseConfig.isDemo)
                Center(
                  child: TextButton(
                    onPressed: _isLoading
                        ? null
                        : () => context.go('/signup?role=$_selectedRole'),
                    child: const Text('Create an account'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleChip(String role, String label, IconData icon, Color color) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedRole = role),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.12) : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : AppColors.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: isSelected ? color : AppColors.textSecondary,
                  size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? color : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
