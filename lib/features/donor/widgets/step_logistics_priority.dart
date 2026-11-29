import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';

class StepLogisticsPriority extends StatelessWidget {
  const StepLogisticsPriority({
    super.key,
    required this.pickupPreference,
    required this.declarationAccepted,
    required this.onPickupPreferenceChanged,
    required this.onDeclarationChanged,
    required this.consumptionWindow,
  });

  final String pickupPreference;
  final bool declarationAccepted;
  final ValueChanged<String> onPickupPreferenceChanged;
  final ValueChanged<bool> onDeclarationChanged;
  final double consumptionWindow;

  static const preferences = [
    'FoodBridge Rider',
    'NGO Pickup',
    'I will drop it off'
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Logistics & Priority',
              style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(
            'Review the calculated rescue priority and set delivery preferences.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 32),
          _buildPriorityCard(context),
          const SizedBox(height: 32),
          Text('Pickup Preference',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: preferences.map((preference) {
              final isSelected = pickupPreference == preference;
              return ChoiceChip(
                label: Text(preference),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) onPickupPreferenceChanged(preference);
                },
                backgroundColor: AppColors.surfaceVariant,
                selectedColor: AppColors.primary.withOpacity(0.1),
                labelStyle: TextStyle(
                  color: isSelected ? AppColors.primary : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                      color:
                          isSelected ? AppColors.primary : Colors.transparent),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: declarationAccepted,
                    onChanged: (value) => onDeclarationChanged(value ?? false),
                    activeColor: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Donor Declaration',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        'I confirm that the provided information is accurate and the food has been handled safely according to the stated condition.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.urgent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.urgent.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                    color: AppColors.urgent, shape: BoxShape.circle),
                child: const Icon(LucideIcons.alertTriangle,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    consumptionWindow <= 6
                        ? 'Rescue Priority: URGENT'
                        : 'Rescue Priority: NORMAL',
                    style: const TextStyle(
                        color: AppColors.urgent,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  Text(
                    '${consumptionWindow.toInt()} hour consumption window',
                    style: TextStyle(
                        color: AppColors.urgent.withOpacity(0.8), fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: AppColors.urgent.withOpacity(0.25)),
          const SizedBox(height: 8),
          _buildLogisticsRow('Remaining window',
              '${consumptionWindow.toInt()}h', AppColors.urgent),
          _buildLogisticsRow('Estimated travel', '24m', AppColors.textPrimary),
          _buildLogisticsRow('Pickup overhead', '10m', AppColors.textPrimary),
        ],
      ),
    );
  }

  Widget _buildLogisticsRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(color: AppColors.textPrimary, fontSize: 14)),
          Text(value,
              style: TextStyle(
                  color: valueColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14)),
        ],
      ),
    );
  }
}
