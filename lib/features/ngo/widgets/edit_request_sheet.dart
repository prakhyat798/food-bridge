import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';

/// Opens a bottom sheet for editing an open NGO request.
Future<void> showEditRequestSheet(BuildContext context, NgoRequest request) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => EditRequestSheet(request: request),
  );
}

class EditRequestSheet extends ConsumerStatefulWidget {
  const EditRequestSheet({super.key, required this.request});

  final NgoRequest request;

  @override
  ConsumerState<EditRequestSheet> createState() => _EditRequestSheetState();
}

class _EditRequestSheetState extends ConsumerState<EditRequestSheet> {
  static const _categories = [
    'Cooked Meals',
    'Raw Ingredients',
    'Packaged Food',
    'Beverages',
  ];
  static const _urgencies = ['Low', 'Normal', 'High'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _peopleController;
  late final TextEditingController _timeController;
  late final TextEditingController _notesController;
  late String _category;
  late String _urgency;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final request = widget.request;
    _peopleController =
        TextEditingController(text: request.peopleCount.toString());
    _timeController = TextEditingController(text: request.requiredBy);
    _notesController = TextEditingController(text: request.notes ?? '');
    _category = _categories.contains(request.category)
        ? request.category
        : _categories.first;
    _urgency =
        _urgencies.contains(request.urgency) ? request.urgency : 'Normal';
  }

  @override
  void dispose() {
    _peopleController.dispose();
    _timeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    final original = widget.request;
    final notes = _notesController.text.trim();
    // Built directly (not with copyWith) so notes can be cleared.
    final updated = NgoRequest(
      id: original.id,
      userId: original.userId,
      ngoName: original.ngoName,
      category: _category,
      peopleCount: int.parse(_peopleController.text.trim()),
      requiredBy: _timeController.text.trim(),
      urgency: _urgency,
      notes: notes.isEmpty ? null : notes,
      status: original.status,
      distance: original.distance,
    );

    final saved = await ref
        .read(ngoRequestsProvider.notifier)
        .updateRequestDetails(updated);
    if (!mounted) return;
    setState(() => _isSaving = false);

    final messenger = ScaffoldMessenger.of(context);
    if (saved) {
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Request updated.')));
    } else {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Could not update the request. It may already be matched.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Edit request', style: textTheme.titleLarge),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(widget.request.ngoName,
                  style: textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 20),
              Text('Food Category', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in _categories)
                    ChoiceChip(
                      label: Text(cat),
                      selected: _category == cat,
                      onSelected: (selected) {
                        if (selected) setState(() => _category = cat);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _peopleController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of People to Feed',
                  prefixIcon: Icon(LucideIcons.users),
                ),
                validator: (value) {
                  final count = int.tryParse(value?.trim() ?? '');
                  return count == null || count <= 0
                      ? 'Enter a number greater than 0'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _timeController,
                decoration: const InputDecoration(
                  labelText: 'Required By (Time)',
                  prefixIcon: Icon(LucideIcons.clock),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter when you need the food'
                    : null,
              ),
              const SizedBox(height: 20),
              Text('Urgency', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final level in _urgencies)
                    ChoiceChip(
                      label: Text(level),
                      selected: _urgency == level,
                      onSelected: (selected) {
                        if (selected) setState(() => _urgency = level);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Additional Notes',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
