import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bouncing_button.dart';
import '../../core/providers/app_providers.dart';
import '../../core/config/supabase_config.dart';

enum DeliveryState { goingToPickup, atPickup, inTransit, atDropoff, delivered }

class ActiveDeliveryScreen extends ConsumerStatefulWidget {
  const ActiveDeliveryScreen({super.key, this.job});

  final RiderJob? job;

  @override
  ConsumerState<ActiveDeliveryScreen> createState() =>
      _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends ConsumerState<ActiveDeliveryScreen> {
  DeliveryState _currentState = DeliveryState.goingToPickup;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentState = switch (widget.job?.status) {
      'at_pickup' => DeliveryState.atPickup,
      'in_transit' => DeliveryState.inTransit,
      'at_dropoff' => DeliveryState.atDropoff,
      'delivered' => DeliveryState.delivered,
      _ => DeliveryState.goingToPickup,
    };
  }

  // Mock coordinates (Mumbai area)
  static const _pickupLatLng = LatLng(19.0760, 72.8777);
  static const _dropoffLatLng = LatLng(19.0596, 72.8295);
  static const _riderLatLng = LatLng(19.0680, 72.8550);

  void _returnToJobs() => context.go('/rider/home?tab=jobs');

  void _progressState() {
    if (_isSaving) return;
    switch (_currentState) {
      case DeliveryState.goingToPickup:
        _advance(DeliveryState.atPickup, 'at_pickup');
        break;
      case DeliveryState.atPickup:
        _confirmHandoff(
            'Confirm pickup',
            'Confirm you received the food from the donor.',
            DeliveryState.inTransit,
            'in_transit');
        break;
      case DeliveryState.inTransit:
        _advance(DeliveryState.atDropoff, 'at_dropoff');
        break;
      case DeliveryState.atDropoff:
        _confirmHandoff(
            'Confirm delivery',
            'Confirm the NGO received the food.',
            DeliveryState.delivered,
            'delivered');
        break;
      case DeliveryState.delivered:
        _returnToJobs();
        break;
    }
  }

  Future<void> _advance(DeliveryState next, String status) async {
    setState(() => _isSaving = true);
    final saved = await _persistStatus(status);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (saved) _currentState = next;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not update the delivery. Please try again.')));
    } else if (next == DeliveryState.delivered) {
      _showSuccessSheet();
    }
  }

  Future<bool> _persistStatus(String status) async {
    final job = widget.job;
    if (job == null) return SupabaseConfig.isDemo;
    final saved =
        await ref.read(riderJobsProvider.notifier).updateStatus(job.id, status);
    if (!saved) return false;
    if (SupabaseConfig.isDemo && job.donationId.isNotEmpty) {
      if (status == 'delivered') {
        ref
            .read(donationsProvider.notifier)
            .updateStatus(job.donationId, DonationStatus.delivered);
      } else if (status == 'in_transit' || status == 'at_pickup') {
        ref
            .read(donationsProvider.notifier)
            .updateStatus(job.donationId, DonationStatus.inTransit);
      }
    }
    return true;
  }

  Future<void> _confirmHandoff(
      String title, String message, DeliveryState next, String status) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _advance(next, status);
  }

  void _showSuccessSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: AppColors.accent.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: const Icon(LucideIcons.checkCircle,
                    color: AppColors.accent, size: 64),
              ),
              const SizedBox(height: 24),
              Text('Delivery Complete!',
                  style: Theme.of(sheetContext).textTheme.displayMedium),
              const SizedBox(height: 8),
              Text('The food has reached its destination.',
                  style: Theme.of(sheetContext).textTheme.bodyMedium),
              const SizedBox(height: 32),
              PrimaryBouncingButton(
                text: 'Return to Jobs',
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  if (mounted) _returnToJobs();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.job == null && !SupabaseConfig.isDemo) {
      return Scaffold(
        appBar: AppBar(title: const Text('Active Delivery')),
        body: Center(
          child: TextButton(
            onPressed: _returnToJobs,
            child: const Text('No active delivery. Return to available jobs.'),
          ),
        ),
      );
    }
    final targetLatLng = _currentState == DeliveryState.goingToPickup ||
            _currentState == DeliveryState.atPickup
        ? _pickupLatLng
        : _dropoffLatLng;

    return Scaffold(
      body: Stack(
        children: [
          // Real flutter_map
          FlutterMap(
            options: const MapOptions(
              initialCenter: _riderLatLng,
              initialZoom: 13.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.foodbridge',
              ),
              MarkerLayer(
                markers: [
                  // Rider marker
                  Marker(
                    point: _riderLatLng,
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.primary.withOpacity(0.4),
                              blurRadius: 8)
                        ],
                      ),
                      child: const Icon(LucideIcons.bike,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  // Pickup marker
                  Marker(
                    point: _pickupLatLng,
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.warning,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(LucideIcons.home,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  // Dropoff marker
                  Marker(
                    point: _dropoffLatLng,
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(LucideIcons.building,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [_riderLatLng, targetLatLng],
                    strokeWidth: 4,
                    color: AppColors.primary.withOpacity(0.7),
                    isDotted: true,
                  ),
                ],
              ),
            ],
          ),

          // Header
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white,
                    child: IconButton(
                      icon: const Icon(LucideIcons.arrowLeft,
                          color: AppColors.textPrimary),
                      onPressed: _returnToJobs,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: widget.job?.isUrgent == true
                          ? AppColors.urgent
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.job?.isUrgent == true
                          ? 'URGENT · MAP PREVIEW'
                          : 'MAP PREVIEW',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom sheet
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, -2))
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusIndicator(),
                  const SizedBox(height: 24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Target Location',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary)),
                      Text(
                        _currentState == DeliveryState.goingToPickup ||
                                _currentState == DeliveryState.atPickup
                            ? 'Donor Location'
                            : widget.job?.ngoName ?? 'Helping Hands NGO',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  PrimaryBouncingButton(
                    text: _isSaving ? 'Saving…' : _getButtonText(),
                    color: _currentState == DeliveryState.atPickup ||
                            _currentState == DeliveryState.atDropoff
                        ? AppColors.accent
                        : AppColors.primary,
                    onPressed: _progressState,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator() {
    return Row(
      children: [
        _buildDot(DeliveryState.goingToPickup),
        _buildLine(DeliveryState.atPickup),
        _buildDot(DeliveryState.atPickup),
        _buildLine(DeliveryState.inTransit),
        _buildDot(DeliveryState.inTransit),
        _buildLine(DeliveryState.atDropoff),
        _buildDot(DeliveryState.atDropoff),
      ],
    );
  }

  Widget _buildDot(DeliveryState state) {
    bool isActive = _currentState.index >= state.index;
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: isActive ? AppColors.primary : AppColors.surfaceVariant,
        shape: BoxShape.circle,
        border:
            Border.all(color: isActive ? AppColors.primary : AppColors.border),
      ),
    );
  }

  Widget _buildLine(DeliveryState state) {
    bool isActive = _currentState.index >= state.index;
    return Expanded(
      child: Container(
        height: 2,
        color: isActive ? AppColors.primary : AppColors.border,
      ),
    );
  }

  String _getButtonText() {
    switch (_currentState) {
      case DeliveryState.goingToPickup:
        return 'Arrived at Pickup';
      case DeliveryState.atPickup:
        return 'Confirm Pickup';
      case DeliveryState.inTransit:
        return 'Arrived at Drop-off';
      case DeliveryState.atDropoff:
        return 'Confirm Delivery';
      case DeliveryState.delivered:
        return 'Done';
    }
  }
}
