import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/splash_screen.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/auth/role_selection_screen.dart';
import '../../features/donor/donor_home_screen.dart';
import '../../features/donor/donation_tracking_screen.dart';
import '../../features/ngo/ngo_home_screen.dart';
import '../../features/ngo/create_request_screen.dart';
import '../../features/rider/rider_home_screen.dart';
import '../../features/rider/active_delivery_screen.dart';
import '../../features/donor/create_donation_screen.dart';
import '../../features/admin/admin_approvals_screen.dart';
import '../../core/providers/app_providers.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      if (!authState.isInitialized) return null;

      final loc = state.matchedLocation;
      final isPublic = loc == '/' ||
          loc == '/onboarding' ||
          loc == '/login' ||
          loc == '/signup' ||
          loc == '/role-selection';

      // 1. Unauthenticated users cannot access protected features
      if (!authState.isLoggedIn && !isPublic) {
        return '/login';
      }

      // 2. Authenticated users visiting login/onboarding go directly to their role home
      if (authState.isLoggedIn &&
          (loc == '/login' ||
              loc == '/signup' ||
              loc == '/onboarding' ||
              loc == '/role-selection')) {
        switch (authState.role) {
          case 'ngo':
            return '/ngo/home';
          case 'rider':
            return '/rider/home';
          case 'donor':
          default:
            return '/donor/home';
        }
      }

      // 3. Role-based isolation
      if (authState.isLoggedIn && authState.role != null) {
        final role = authState.role!;
        if (loc.startsWith('/donor/') && role != 'donor') {
          return role == 'ngo' ? '/ngo/home' : '/rider/home';
        }
        if (loc.startsWith('/ngo/') && role != 'ngo') {
          return role == 'donor' ? '/donor/home' : '/rider/home';
        }
        if (loc.startsWith('/rider/') && role != 'rider') {
          return role == 'donor' ? '/donor/home' : '/ngo/home';
        }
      }

      // 4. Only admins can open the approval screen.
      if (loc.startsWith('/admin') && !authState.isAdmin) {
        switch (authState.role) {
          case 'ngo':
            return '/ngo/home';
          case 'rider':
            return '/rider/home';
          default:
            return '/donor/home';
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const OnboardingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: LoginScreen(
              initialRole: state.uri.queryParameters['role'] ?? 'donor'),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                  parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            );
          },
        ),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => SignUpScreen(
            initialRole: state.uri.queryParameters['role'] ?? 'donor'),
      ),
      GoRoute(
        path: '/role-selection',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const RoleSelectionScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                  parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            );
          },
        ),
      ),
      // Donor Routes
      GoRoute(
        path: '/donor/home',
        builder: (context, state) => const DonorHomeScreen(),
      ),
      GoRoute(
        path: '/donor/create-donation',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const CreateDonationScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                  parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            );
          },
        ),
      ),
      GoRoute(
        path: '/donor/track-donation',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            child: state.extra is Donation
                ? DonationTrackingScreen(donation: state.extra as Donation)
                : Scaffold(
                    appBar: AppBar(title: const Text('Track Donation')),
                    body: Center(
                      child: TextButton(
                        onPressed: () => context.go('/donor/home'),
                        child: const Text(
                            'Donation not found. Return to your donations.'),
                      ),
                    ),
                  ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                    parent: animation, curve: Curves.easeOutCubic)),
                child: child,
              );
            },
          );
        },
      ),
      // NGO Routes
      GoRoute(
        path: '/ngo/home',
        builder: (context, state) => const NgoHomeScreen(),
      ),
      GoRoute(
        path: '/ngo/create-request',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: const CreateRequestScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                  parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            );
          },
        ),
      ),
      // Rider Routes
      GoRoute(
        path: '/rider/home',
        builder: (context, state) => RiderHomeScreen(
          initialTab: state.uri.queryParameters['tab'] == 'jobs' ? 1 : 0,
        ),
      ),
      GoRoute(
        path: '/rider/active-delivery',
        pageBuilder: (context, state) => CustomTransitionPage(
          child: ActiveDeliveryScreen(
            job: state.extra is RiderJob ? state.extra as RiderJob : null,
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      ),
      // Admin
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminApprovalsScreen(),
      ),
    ],
  );
});
