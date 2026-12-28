import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/utils/validators.dart';
import 'package:jevvels/ui/ui.dart';

typedef MetalsChanged = void Function(List<Map<String, dynamic>> metals);

class BuildMetalsSection extends StatefulWidget {
  final MetalsChanged? onMetalsChanged;
  final List<Map<String, dynamic>>? metals;

  const BuildMetalsSection({
    super.key,
    this.onMetalsChanged,
    this.metals,
  });

  @override
  State<BuildMetalsSection> createState() => _BuildMetalsSectionState();
}

class _BuildMetalsSectionState extends State<BuildMetalsSection> {
  // Preset options
  static const List<String> _metalOptions = [
    'Gold',
    'Silver',
    'Platinum',
    'Copper',
    'Zinc',
    'Other',
  ];

  static const List<String> _goldKaratOptions = [
    '16',
    '18',
    '20',
    '22',
    '24',
  ];

  static const List<String> _purityOptions = [
    '999',
    '995',
    '990',
    '958',
    '950',
    '925',
  ];

  late List<Map<String, dynamic>> metalEntries;

  @override
  void initState() {
    super.initState();
    metalEntries = widget.metals ??
        [
          {
            "metal": null,
            "weight": null,
            "is_karat": true,
            "karat": null,
            "purity": null,
          }
        ];
  }

  void _notifyParent() {
    widget.onMetalsChanged?.call(List<Map<String, dynamic>>.from(metalEntries));
  }

  void _autoDetectMode(Map<String, dynamic> metal) {
    final type = (metal["metal"] ?? "").toString().toLowerCase();

    if (type.contains("gold")) {
      metal["is_karat"] = true; // Gold uses karat
      metal["purity"] = null;
    } else if (type.contains("silver") || type.contains("platinum")) {
      metal["is_karat"] = false; // Silver + Platinum use purity
      metal["karat"] = null;
    } else {
      // Other metals → default to purity style numbers
      metal["is_karat"] = false;
      metal["karat"] = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Metals Used', style: context.jevText.heading),
        const SizedBox(height: 10),

        ...metalEntries.asMap().entries.map((entry) {
          final index = entry.key;
          final metal = entry.value;

          final String? selectedMetal = _metalOptions.contains(metal["metal"])
              ? metal["metal"]
              : null;

          final bool isKarat = metal["is_karat"] == true;

          return Column(
            // Keeps each row's text with its own metal when a row is removed
            key: ObjectKey(metal),
            children: [
              // Row 1: Metal + Weight
              Row(
                children: [
                  // 🔹 Metal dropdown
                  Expanded(
                    child: JevDropdown(
                      label: 'Metal',
                      value: selectedMetal,
                      validator: (value) =>
                          value == null ? 'Choose a metal' : null,
                      options: _metalOptions,
                      onChanged: (val) {
                        setState(() {
                          metal["metal"] = val;
                          _autoDetectMode(metal);
                          _notifyParent();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  // 🔹 Weight text field
                  Expanded(
                    child: JevTextField(
                      label: 'Weight (g)',
                      initialValue: metal["weight"],
                      validator: validateWeight,
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        metal["weight"] = v;
                        _notifyParent();
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Row 2: Karat/Purity mode + Karat/Purity dropdown
              Row(
                children: [
                  // Mode selector (Karat / Purity)
                  DropdownButton<bool>(
                    value: isKarat,
                    dropdownColor: context.jevColors.surface,
                    iconEnabledColor: context.jevColors.accentText,
                    style: context.jevText.body,
                    items: const [
                      DropdownMenuItem(value: true, child: Text("Karat")),
                      DropdownMenuItem(value: false, child: Text("Purity")),
                    ],
                    onChanged: (value) {
                      setState(() {
                        metal["is_karat"] = value;
                        metal["karat"] = null;
                        metal["purity"] = null;
                        _notifyParent();
                      });
                    },
                  ),

                  const SizedBox(width: 12),

                  // Karat or Purity dropdown
                  Expanded(
                    child: JevDropdown(
                      label: isKarat ? 'Karat' : 'Purity',
                      value: isKarat ? metal["karat"] : metal["purity"],
                      options: isKarat ? _goldKaratOptions : _purityOptions,
                      onChanged: (val) {
                        setState(() {
                          if (isKarat) {
                            metal["karat"] = val;
                          } else {
                            metal["purity"] = val;
                          }
                          _notifyParent();
                        });
                      },
                    ),
                  ),

                  // An entry needs at least one metal
                  if (metalEntries.length > 1)
                    IconButton(
                      icon: Icon(Icons.remove_circle_outline,
                          color: context.jevColors.danger),
                      onPressed: () {
                        setState(() {
                          metalEntries.removeAt(index);
                          _notifyParent();
                        });
                      },
                    ),
                ],
              ),

              const SizedBox(height: 10),
            ],
          );
        }),

        TextButton.icon(
          onPressed: () {
            setState(() {
              metalEntries.add({
                "metal": null,
                "weight": null,
                "is_karat": true,
                "karat": null,
                "purity": null,
              });
              _notifyParent();
            });
          },
          icon: const Icon(Icons.add),
          label: const Text('Add Metal'),
        ),
      ],
    );
  }
}
