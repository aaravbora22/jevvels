import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/utils/validators.dart';
import 'package:jevvels/ui/ui.dart';

typedef PricingChanged = void Function(Map<String, dynamic> pricing);

class BuildPricingSection extends StatefulWidget {
  final PricingChanged? onPricingChanged;
  const BuildPricingSection({super.key, this.onPricingChanged});

  @override
  State<BuildPricingSection> createState() => _BuildPricingSectionState();
}

class _BuildPricingSectionState extends State<BuildPricingSection> {
  String _currency = 'INR';
  final List<String> _currencies = ['INR',];
  final TextEditingController priceController = TextEditingController();
  final TextEditingController makingCostController = TextEditingController();
  final TextEditingController metalRateController = TextEditingController();

  void _notifyParent() {
    if (widget.onPricingChanged != null) {
      widget.onPricingChanged!({
        'currency': _currency,
        'totalPrice': priceController.text,
        'makingCost': makingCostController.text,
        'metalRate': metalRateController.text,
      });
    }
  }

  Widget _buildPricingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pricing Details', style: context.jevText.heading),
        const SizedBox(height: 10),
        Row(
          children: [
            DropdownButton<String>(
              value: _currency,
              dropdownColor: context.jevColors.surface,
              iconEnabledColor: context.jevColors.accentText,
              style: context.jevText.body,
              items: _currencies
                  .map((cur) => DropdownMenuItem(
                        value: cur,
                        child: Text(cur),
                      ))
                  .toList(),
              onChanged: (val) {
                setState(() {
                  _currency = val!;
                  _notifyParent();
                });
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: JevTextField(
                label: 'Total Price',
                controller: priceController,
          isNumber: true,
          optional: true,
          validator: validateOptionalAmount,
                hint: 'Amount Paid',
                onChanged: (_) => _notifyParent(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        JevTextField(
          label: 'Making Cost (per gram)',
          controller: makingCostController,
          isNumber: true,
          optional: true,
          validator: validateOptionalAmount,
          onChanged: (_) => _notifyParent(),
        ),
        const SizedBox(height: 10),
        JevTextField(
          label: 'Precious Metal/Diamond Rate (per gram)',
          controller: metalRateController,
          hint: '',
          isNumber: true,
          optional: true,
          validator: validateOptionalAmount,
          onChanged: (_) => _notifyParent(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildPricingSection();
  }
}
