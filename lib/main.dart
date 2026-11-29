import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/theme/app_theme.dart';
import 'core/routing/app_router.dart';
import 'core/config/supabase_config.dart';
import 'core/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
  }

  runApp(const ProviderScope(child: FoodBridgeApp()));
}

class FoodBridgeApp extends ConsumerWidget {
  const FoodBridgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'FoodBridge',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      // The current screens use the light palette for custom cards and labels.
      // Keep the presentation consistent on hosts configured for dark mode.
      themeMode: ThemeMode.light,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      builder: (context, child) {
        if (MediaQuery.sizeOf(context).width < 700) {
          return child ?? const SizedBox.shrink();
        }
        return LayoutBuilder(builder: (context, constraints) {
          const appWidth = 480.0;
          final appHeight = constraints.maxHeight - 32;
          final phone = Container(
            width: appWidth,
            height: appHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x260F172A),
                  blurRadius: 36,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: Size(appWidth, appHeight),
              ),
              child: child ?? const SizedBox.shrink(),
            ),
          );
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFE7F0FF), Color(0xFFF5F8FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: constraints.maxWidth >= 980
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _ShowcaseIntro(),
                        const SizedBox(width: 36),
                        phone,
                      ],
                    )
                  : phone,
            ),
          );
        });
      },
    );
  }
}

class _ShowcaseIntro extends StatelessWidget {
  const _ShowcaseIntro();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 350,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.volunteer_activism_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(height: 28),
          Text('FoodBridge',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 12),
          Text('Rescue surplus.\nFeed the future.',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontSize: 40,
                    height: 1.08,
                    letterSpacing: -1.5,
                  )),
          const SizedBox(height: 18),
          Text(
            'A clear path from available food to the people who need it.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
          ),
          const SizedBox(height: 30),
          const _FlowStep(number: '01', label: 'Donors list surplus food'),
          const SizedBox(height: 12),
          const _FlowStep(number: '02', label: 'NGOs identify demand'),
          const SizedBox(height: 12),
          const _FlowStep(number: '03', label: 'Riders complete delivery'),
          if (SupabaseConfig.isDemo) ...[
            const SizedBox(height: 28),
            Text('DEMO MODE  •  SAMPLE DATA',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    )),
          ],
        ],
      ),
    );
  }
}

class _FlowStep extends StatelessWidget {
  const _FlowStep({required this.number, required this.label});

  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFDCE9FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(number,
              style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  )),
        ),
      ],
    );
  }
}
