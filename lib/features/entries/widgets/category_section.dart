import 'package:flutter/material.dart';
import 'package:jevvels/features/entries/widgets/validators.dart';
import 'package:jevvels/core/ui/ui.dart';

typedef CategoryChanged = void Function(
  String category,
  String? customCategory,
);

class BuildCategorySection extends StatelessWidget {
  static const presets = ['Necklace', 'Ring', 'Bracelet', 'Earring'];

  final CategoryChanged? onCategoryChanged;
  final String selectedCategory;
  final TextEditingController customCategoryController;

  const BuildCategorySection({
    super.key,
    this.onCategoryChanged,
    required this.selectedCategory,
    required this.customCategoryController,
  });

  void _notifyCategoryChanged(String newCategory, String? custom) {
    if (onCategoryChanged != null) {
      onCategoryChanged!(newCategory, custom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOther = selectedCategory == 'Other';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Category', style: context.jevText.heading),
        const SizedBox(height: 5),
        JevDropdown(
          value: selectedCategory,
          options: const [...presets, 'Other'],
          onChanged: (value) {
            if (value == null) return;

            // if user switches away from "Other", wipe custom text
            if (value != 'Other') {
              customCategoryController.text = '';
              _notifyCategoryChanged(value, null);
            } else {
              // going to Other -> use whatever is in the text field (may be empty)
              _notifyCategoryChanged(value, customCategoryController.text);
            }
          },
        ),
        if (isOther)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: JevTextField(
              label: 'Custom Category',
              validator: validateRequired,
              controller: customCategoryController,
              onChanged: (val) {
                // selectedCategory is "Other" here
                _notifyCategoryChanged(selectedCategory, val);
              },
            ),
          ),
      ],
    );
  }
}
