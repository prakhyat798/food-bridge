import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key, this.initialRole = 'donor'});

  final String initialRole;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late String _role;
  bool _loading = false;
  bool _showPassword = false;
  bool _awaitingConfirmation = false;

  @override
  void initState() {
    super.initState();
    _role = {'donor', 'ngo', 'rider'}.contains(widget.initialRole)
        ? widget.initialRole
        : 'donor';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final auth = ref.read(authProvider.notifier);
    final created = await auth.createEmailAccount(
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      role: _role,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (!created) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(auth.lastAuthError ??
            'Could not create the account. Check the details and try again.'),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 6),
      ));
      return;
    }

    final session = ref.read(authProvider);
    if (!session.isLoggedIn) {
      setState(() => _awaitingConfirmation = true);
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

  Future<void> _resendConfirmation() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) return;
    setState(() => _loading = true);
    final auth = ref.read(authProvider.notifier);
    final ok = await auth.resendConfirmationEmail(email);
    if (!mounted) return;
    setState(() => _loading = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'Confirmation email resent to $email'
          : (auth.lastAuthError ?? 'Could not resend confirmation email.')),
      backgroundColor: ok ? AppColors.accent : AppColors.error,
      duration: const Duration(seconds: 6),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
            Text(_awaitingConfirmation ? 'Check your email' : 'Create Account'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.go('/onboarding'),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _awaitingConfirmation
                ? _buildConfirmation(context)
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          Text('Join FoodBridge',
                              style: Theme.of(context).textTheme.displayMedium),
                          const SizedBox(height: 8),
                          Text(
                            'Create one account for the app and website.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 28),
                          Text('I am joining as',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              _roleChip('donor', 'Donor', LucideIcons.heart),
                              _roleChip('ngo', 'NGO', LucideIcons.building),
                              _roleChip('rider', 'Rider', LucideIcons.bike),
                            ],
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(LucideIcons.user),
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? 'Enter your name'
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(LucideIcons.mail),
                            ),
                            validator: (value) =>
                                RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                        .hasMatch(value?.trim() ?? '')
                                    ? null
                                    : 'Enter a valid email address',
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: !_showPassword,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: 'Password',
                              helperText: 'At least 6 characters',
                              prefixIcon: const Icon(LucideIcons.lock),
                              suffixIcon: IconButton(
                                tooltip: _showPassword
                                    ? 'Hide password'
                                    : 'Show password',
                                icon: Icon(_showPassword
                                    ? LucideIcons.eyeOff
                                    : LucideIcons.eye),
                                onPressed: () => setState(
                                    () => _showPassword = !_showPassword),
                              ),
                            ),
                            validator: (value) => (value?.length ?? 0) < 6
                                ? 'Use at least 6 characters'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirmController,
                            obscureText: !_showPassword,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: const InputDecoration(
                              labelText: 'Confirm password',
                              prefixIcon: Icon(LucideIcons.lockKeyhole),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Confirm your password';
                              }
                              return value == _passwordController.text
                                  ? null
                                  : 'Passwords do not match';
                            },
                          ),
                          const SizedBox(height: 28),
                          FilledButton(
                            onPressed: _loading ? null : _createAccount,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              backgroundColor: AppColors.primary,
                            ),
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('Create Account'),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => context.go('/login?role=$_role'),
                            child:
                                const Text('Already have an account? Sign in'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _roleChip(String value, String label, IconData icon) {
    return ChoiceChip(
      avatar: Icon(icon,
          size: 17, color: _role == value ? Colors.white : AppColors.primary),
      label: Text(label),
      selected: _role == value,
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
          color: _role == value ? Colors.white : AppColors.textPrimary),
      onSelected: (_) => setState(() => _role = value),
    );
  }

  Widget _buildConfirmation(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(LucideIcons.mailCheck, size: 64, color: AppColors.accent),
          const SizedBox(height: 24),
          Text('Confirm your email',
              style: Theme.of(context).textTheme.displayMedium,
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(
            'We sent a confirmation link to ${_emailController.text.trim()}. Open it, then sign in with your new account.\n\nIf no email arrives, check spam or turn off "Confirm email" in Supabase Dashboard → Authentication → Providers → Email for instant sign-in.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => context.go('/login?role=$_role'),
            child: const Text('Go to Sign In'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _loading ? null : _resendConfirmation,
            child: const Text('Resend Confirmation Email'),
          ),
        ],
      ),
    );
  }
}
