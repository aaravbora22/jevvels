import 'package:flutter/material.dart';
import 'package:jevvels/features/entries/widgets/validators.dart';
import 'package:jevvels/core/ui/ui.dart';

typedef PricingChanged = void Function(Map<String, dynamic> pricing);

class BuildPricingSection extends StatefulWidget {
  final PricingChanged? onPricingChanged;

  /// What the fields start with, keyed as in [onPricingChanged].
  final Map<String, dynamic>? initial;

  const BuildPricingSection({super.key, this.onPricingChanged, this.initial});

  @override
  State<BuildPricingSection> createState() => _BuildPricingSectionState();
}

class _BuildPricingSectionState extends State<BuildPricingSection> {
  String _currency = 'USD';
  final List<String> _currencies = ['USD'];
  late final priceController = _controller('totalPrice');
  late final makingCostController = _controller('makingCost');
  late final metalRateController = _controller('metalRate');

  TextEditingController _controller(String key) =>
      TextEditingController(text: widget.initial?[key] as String?);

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
