import 'package:flutter/material.dart';
import 'package:jevvels/core/ui/ui.dart';

typedef ShopChanged = void Function(String shopName);

class BuildShopSection extends StatelessWidget {
  final ShopChanged? onShopChanged;
  final TextEditingController controller;

  const BuildShopSection({
    super.key,
    this.onShopChanged,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return JevTextField(
      label: 'Store Name',
      optional: true,
      controller: controller,
      hint: 'Enter store name',
      onChanged: (val) {
        onShopChanged?.call(val);
      },
    );
  }
}
