import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../shared/impact_screen.dart';
import '../shared/widgets/notifications_sheet.dart';
import '../admin/admin_entry_button.dart';
import 'widgets/request_card.dart';
import 'widgets/donor_dashboard_tab.dart';
import 'widgets/donor_profile_tab.dart';

class DonorHomeScreen extends ConsumerStatefulWidget {
  const DonorHomeScreen({super.key});

  @override
  ConsumerState<DonorHomeScreen> createState() => _DonorHomeScreenState();
}

class _DonorHomeScreenState extends ConsumerState<DonorHomeScreen> {
  int _currentIndex = 0;
  String _searchQuery = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Cooked Meals',
    'Raw Ingredients',
    'Packaged Food',
    'Beverages',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle()),
        actions: [
          const AdminEntryButton(),
          IconButton(
            icon: const Icon(LucideIcons.bell),
            onPressed: () => NotificationsSheet.show(context, role: 'donor'),
          )
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _currentIndex == 0 || _currentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/donor/create-donation'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Donate Food'),
              elevation: 4,
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withOpacity(0.15),
        destinations: const [
          NavigationDestination(
            icon: Icon(LucideIcons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.search),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.plusCircle),
            label: 'Donate',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.activity),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(LucideIcons.user),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  String _getTitle() {
    switch (_currentIndex) {
      case 0: return 'FoodBridge';
      case 1: return 'Explore Requests';
      case 2: return 'Donate';
      case 3: return 'Your Activity';
      case 4: return 'Profile';
      default: return 'FoodBridge';
    }
  }

  Widget _buildBody() {
    switch (_currentIndex) {
      case 0: return const DonorDashboardTab();
      case 1: return _buildExploreTab();
      case 2:
        // Immediately navigate on tap
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_currentIndex == 2) {
            context.push('/donor/create-donation');
            setState(() => _currentIndex = 0);
          }
        });
        return const DonorDashboardTab();
      case 3: return const ImpactScreen();
      case 4: return const DonorProfileTab();
      default: return const DonorDashboardTab();
    }
  }

  Widget _buildExploreTab() {
    final allRequests = ref.watch(ngoRequestsProvider);
    final filtered = allRequests.where((req) {
      final matchesSearch = _searchQuery.isEmpty ||
          req.ngoName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          req.category.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCat = _selectedCategory == 'All' || req.category == _selectedCategory;
      return matchesSearch && matchesCat;
    }).toList();

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val.trim()),
            decoration: InputDecoration(
              hintText: 'Search NGO or food category...',
              prefixIcon: const Icon(LucideIcons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ),

        // Filter chips
        SizedBox(
          height: 48,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (ctx, i) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final cat = _categories[i];
              final isSelected = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(cat),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) setState(() => _selectedCategory = cat);
                },
                backgroundColor: AppColors.surface,
                selectedColor: AppColors.primary.withOpacity(0.15),
                labelStyle: TextStyle(
                  color: isSelected ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
                side: BorderSide(
                  color: isSelected ? AppColors.primary : AppColors.border,
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 8),

        // Request cards list
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.searchX, size: 48, color: AppColors.textDisabled.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      Text('No requests found', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('Try adjusting your search or filters.', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final req = filtered[i];
                    return RequestCard(
                      ngoName: req.ngoName,
                      title: '${req.category} for ${req.peopleCount} People',
                      quantity: '${req.peopleCount} People',
                      timeRequired: req.requiredBy,
                      distance: '${req.distance} km',
                      isUrgent: req.urgency == 'High',
                      onDonateTap: () => context.push('/donor/create-donation'),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
