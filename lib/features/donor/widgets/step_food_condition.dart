import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';

class StepFoodCondition extends StatelessWidget {
  const StepFoodCondition({
    super.key,
    required this.selectedCondition,
    required this.consumptionWindow,
    required this.onConditionChanged,
    required this.onConsumptionWindowChanged,
  });

  final String selectedCondition;
  final double consumptionWindow;
  final ValueChanged<String> onConditionChanged;
  final ValueChanged<double> onConsumptionWindowChanged;

  static const conditions = [
    'Freshly Prepared',
    'Properly Stored (Cold)',
    'Properly Stored (Room Temp)',
    'Packaged (Unopened)',
    'Packaged (Opened)',
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Food Condition',
              style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(
            'Help us determine how urgently this needs to be rescued.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 32),
          Text('Current State', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: conditions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final condition = conditions[index];
                final isSelected = selectedCondition == condition;
                return RadioListTile<String>(
                  title: Text(
                    condition,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  value: condition,
                  groupValue: selectedCondition,
                  activeColor: AppColors.primary,
                  onChanged: (value) {
                    if (value != null) onConditionChanged(value);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Safe Consumption Window',
                  style: Theme.of(context).textTheme.titleLarge),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: _sliderColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${consumptionWindow.toInt()} Hours',
                  style: TextStyle(
                      color: _sliderColor, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _sliderColor,
              thumbColor: _sliderColor,
              overlayColor: _sliderColor.withOpacity(0.2),
            ),
            child: Slider(
              value: consumptionWindow,
              min: 1,
              max: 24,
              divisions: 23,
              onChanged: onConsumptionWindowChanged,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(LucideIcons.info,
                  size: 16, color: AppColors.textDisabled),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Shorter windows will mark this donation as urgent and prioritize nearby riders.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textDisabled),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color get _sliderColor {
    if (consumptionWindow <= 2) return AppColors.urgent;
    if (consumptionWindow <= 6) return AppColors.warning;
    return AppColors.accent;
  }
}
