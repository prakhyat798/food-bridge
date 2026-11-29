import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/bouncing_button.dart';
import 'models/donation_draft.dart';
import 'widgets/step_food_details.dart';
import 'widgets/step_food_condition.dart';
import 'widgets/step_logistics_priority.dart';
import 'widgets/ngo_selection_sheet.dart';

class CreateDonationScreen extends StatefulWidget {
  const CreateDonationScreen({super.key});

  @override
  State<CreateDonationScreen> createState() => _CreateDonationScreenState();
}

class _CreateDonationScreenState extends State<CreateDonationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pageController = PageController();
  final _foodNameController = TextEditingController();
  final _quantityController = TextEditingController();
  final _unitController = TextEditingController();
  final _servingsController = TextEditingController();

  int _currentStep = 0;
  String _selectedType = 'Veg';
  String _selectedCategory = 'Cooked Meals';
  String _selectedCondition = 'Freshly Prepared';
  double _consumptionWindow = 4;
  String _pickupPreference = 'FoodBridge Rider';
  bool _declarationAccepted = false;

  @override
  void dispose() {
    _pageController.dispose();
    _foodNameController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _servingsController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0 && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_currentStep < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    if (!_declarationAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please accept the donor declaration to continue.')),
      );
      return;
    }

    _showNgoSelectionSheet();
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    } else {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/donor/home');
      }
    }
  }

  void _showNgoSelectionSheet() {
    final servings = int.tryParse(_servingsController.text.trim());
    if (servings == null || servings <= 0) return;

    final draft = DonationDraft(
      foodName: _foodNameController.text.trim(),
      category: _selectedCategory,
      quantity: _quantityController.text.trim(),
      unit: _unitController.text.trim(),
      servings: servings,
      condition: _selectedCondition,
      consumptionWindowHours: _consumptionWindow,
      pickupPreference: _pickupPreference,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NgoSelectionSheet(draft: draft),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: _prevStep,
        ),
        title: const Text('Donate Food'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_currentStep + 1) / 3,
            backgroundColor: AppColors.surfaceVariant,
            color: AppColors.primary,
            minHeight: 4,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) => setState(() => _currentStep = index),
                children: [
                  StepFoodDetails(
                    foodNameController: _foodNameController,
                    quantityController: _quantityController,
                    unitController: _unitController,
                    servingsController: _servingsController,
                    selectedType: _selectedType,
                    selectedCategory: _selectedCategory,
                    onTypeChanged: (value) =>
                        setState(() => _selectedType = value),
                    onCategoryChanged: (value) =>
                        setState(() => _selectedCategory = value),
                  ),
                  StepFoodCondition(
                    selectedCondition: _selectedCondition,
                    consumptionWindow: _consumptionWindow,
                    onConditionChanged: (value) =>
                        setState(() => _selectedCondition = value),
                    onConsumptionWindowChanged: (value) =>
                        setState(() => _consumptionWindow = value),
                  ),
                  StepLogisticsPriority(
                    pickupPreference: _pickupPreference,
                    declarationAccepted: _declarationAccepted,
                    consumptionWindow: _consumptionWindow,
                    onPickupPreferenceChanged: (value) =>
                        setState(() => _pickupPreference = value),
                    onDeclarationChanged: (value) =>
                        setState(() => _declarationAccepted = value),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PrimaryBouncingButton(
                  text: _currentStep == 2 ? 'Find NGOs' : 'Continue',
                  onPressed: _nextStep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
