import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class StepFoodDetails extends StatelessWidget {
  const StepFoodDetails({
    super.key,
    required this.foodNameController,
    required this.quantityController,
    required this.unitController,
    required this.servingsController,
    required this.selectedType,
    required this.selectedCategory,
    required this.onTypeChanged,
    required this.onCategoryChanged,
  });

  final TextEditingController foodNameController;
  final TextEditingController quantityController;
  final TextEditingController unitController;
  final TextEditingController servingsController;
  final String selectedType;
  final String selectedCategory;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<String> onCategoryChanged;

  static const categories = [
    'Cooked Meals',
    'Raw Ingredients',
    'Packaged Food',
    'Baked Goods',
    'Beverages',
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What are you donating?',
              style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          Text(
            'Provide basic details about the food.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: foodNameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Food Item Name',
              hintText: 'e.g., Rice and Lentil Curry',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter the food name'
                : null,
          ),
          const SizedBox(height: 24),
          Text('Food Type', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildToggle('Veg', Icons.eco_rounded, Colors.green),
              const SizedBox(width: 16),
              _buildToggle('Non-Veg', Icons.set_meal_rounded, Colors.red),
            ],
          ),
          const SizedBox(height: 24),
          Text('Category', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories.map((category) {
              final isSelected = selectedCategory == category;
              return ChoiceChip(
                label: Text(category),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) onCategoryChanged(category);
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
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: quantityController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Quantity', hintText: 'e.g., 5'),
                  validator: (value) =>
                      _positiveNumberError(value, 'Enter a quantity'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextFormField(
                  controller: unitController,
                  decoration: const InputDecoration(
                      labelText: 'Unit', hintText: 'kg, boxes, etc.'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a unit'
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: servingsController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Estimated Servings (People)',
              hintText: 'e.g., 20',
              prefixIcon: Icon(Icons.people_alt_rounded),
            ),
            validator: (value) => _positiveNumberError(
                value, 'Enter the servings count',
                integerOnly: true),
          ),
        ],
      ),
    );
  }

  String? _positiveNumberError(String? value, String message,
      {bool integerOnly = false}) {
    final parsed = integerOnly
        ? int.tryParse(value?.trim() ?? '')
        : double.tryParse(value?.trim() ?? '');
    return parsed == null || parsed <= 0 ? message : null;
  }

  Widget _buildToggle(String title, IconData icon, Color activeColor) {
    final isSelected = selectedType == title;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTypeChanged(title),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor.withOpacity(0.1)
                : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isSelected ? activeColor : Colors.transparent, width: 2),
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: isSelected ? activeColor : AppColors.textDisabled),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  color: isSelected ? activeColor : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
