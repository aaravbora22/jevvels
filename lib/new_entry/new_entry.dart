import 'dart:io';

import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/utils/build_category_section.dart';
import 'package:jevvels/new_entry/utils/build_image_section.dart';
import 'package:jevvels/new_entry/utils/build_metals_section.dart';
import 'package:jevvels/new_entry/utils/build_notes_section.dart';
import 'package:jevvels/new_entry/utils/build_pricing_section.dart';
import 'package:jevvels/new_entry/utils/build_shop_section.dart';
import 'package:jevvels/new_entry/utils/validators.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jevvels/ui/ui.dart';

class JewelryFormPage extends StatefulWidget {
  const JewelryFormPage({super.key});

  @override
  State<JewelryFormPage> createState() => _JewelryFormPageState();
}

class _JewelryFormPageState extends State<JewelryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final totalWeightController = TextEditingController();
  final shopNameController = TextEditingController();
  final notesController = TextEditingController();
  final priceController = TextEditingController();
  final makingCostController = TextEditingController();
  final metalRateController = TextEditingController();
  final _customCategoryController = TextEditingController();

  String _selectedCategory = 'Necklace';

  @override
  void dispose() {
    totalWeightController.dispose();
    shopNameController.dispose();
    notesController.dispose();
    priceController.dispose();
    makingCostController.dispose();
    metalRateController.dispose();
    super.dispose();
    _customCategoryController.dispose();
  }

  File? _billImage;
  File? _itemImage;
  bool _saving = false;

  List<Map<String, dynamic>> _metals = [
    {
      "metal": null,
      "weight": null,
      "is_karat": true,
      "karat": null,
      "purity": null,
    }
  ];

  Map<String, dynamic>? _pricing;

  /// Marks every problem and scrolls to the first one.
  bool _validateForm() {
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isEmpty) return true;

    double top(FormFieldState<Object?> field) =>
        (field.context.findRenderObject() as RenderBox)
            .localToGlobal(Offset.zero)
            .dy;
    final first = invalid.reduce((a, b) => top(a) <= top(b) ? a : b);
    Scrollable.ensureVisible(
      first.context,
      alignment: 0.3,
      duration: const Duration(milliseconds: 300),
    );
    showJevMessage(context, 'Not saved yet. Please fix the marked fields.');
    return false;
  }

  Future<bool> _confirmUploadDialog() {
    return showJevConfirm(
      context,
      icon: Icons.image,
      title: 'Upload Image?',
      message: 'Do you want to upload this image?',
      confirmLabel: 'Yes',
      cancelLabel: 'No',
      dismissible: false,
    );
  }

  Future<void> _save() async {
    if (_saving || !_validateForm()) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      showJevMessage(context, 'User not logged in!', error: true);
      return;
    }

    final customCategory = _customCategoryController.text.trim();
    final price = (
      total: parseAmount(_pricing?['totalPrice'] as String?),
      makingCost: parseAmount(_pricing?['makingCost'] as String?),
      metalRate: parseAmount(_pricing?['metalRate'] as String?),
    );

    setState(() => _saving = true);
    final kept = <EntryPhoto>[];
    Future<EntryPhoto?> keep(File? picked, String folder) async {
      if (picked == null) return null;
      final photo = await photoUploads.keepPhoto(picked, folder);
      kept.add(photo);
      return photo;
    }

    try {
      final billPhoto = await keep(_billImage, AttachmentSyncQueue.billsFolder);
      final itemPhoto = await keep(_itemImage, AttachmentSyncQueue.itemsFolder);
      await saveEntry(
        db,
        userId: user.id,
        category:
            _selectedCategory == 'Other' ? customCategory : _selectedCategory,
        shop: shopNameController.text.trim(),
        totalWeight: parseWeight(totalWeightController.text)!,
        notes: notesController.text.trim(),
        metals: [
          for (final metal in _metals)
            (
              type: metal['metal'] as String,
              weight: parseWeight(metal['weight'] as String?)!,
              karat: int.tryParse('${metal['karat']}'),
              purity: int.tryParse('${metal['purity']}'),
            ),
        ],
        price: price,
        billPhoto: billPhoto,
        itemPhoto: itemPhoto,
      );
    } catch (e) {
      debugPrint('Could not save the entry: $e');
      for (final photo in kept) {
        await photoUploads.dropPhoto(photo);
      }
      if (!mounted) return;
      setState(() => _saving = false);
      showJevMessage(context, 'Could not save the entry. Please try again.',
          error: true);
      return;
    }

    if (!mounted) return;
    showJevMessage(context, 'Entry saved!');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const Dashboard()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Entry'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: _saving
                ? null
                : () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const Dashboard()),
                    ),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          FocusScope.of(context).unfocus();
        },
        child: Form(
          key: _formKey,
          // Not a ListView: that drops off-screen fields, which skips their
          // validation and loses their text.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BuildImageSection(
                billImage: _billImage,
                itemImage: _itemImage,
                onImagesChanged: (File? bill, File? item) async {
                  // Bill image logic (only if it's a new file)
                  if (bill != null && bill.path != _billImage?.path) {
                    final ok = await _confirmUploadDialog();
                    if (!mounted) return;
                    // On "No" this shows the earlier photo again, if any
                    setState(() {
                      if (ok) _billImage = bill;
                    });
                  }
                  // Item image logic (only if it's a new file)
                  if (item != null && item.path != _itemImage?.path) {
                    final ok = await _confirmUploadDialog();
                    if (!mounted) return;
                    // On "No" this shows the earlier photo again, if any
                    setState(() {
                      if (ok) _itemImage = item;
                    });
                  }
                },
              ),
              const SizedBox(height: 20),
              BuildCategorySection(
                selectedCategory: _selectedCategory,
                customCategoryController: _customCategoryController,
                onCategoryChanged: (cat, customCat) {
                  setState(() {
                    _selectedCategory = cat;
                  });
                },
              ),
              const SizedBox(height: 20),
              BuildMetalsSection(
                metals: _metals,
                onMetalsChanged: (List<Map<String, dynamic>> metals) {
                  setState(() {
                    _metals = metals;
                  });
                },
              ),
              const SizedBox(height: 20),
              JevTextField(
                label: 'Total Weight (g)',
                isNumber: true,
                controller: totalWeightController,
                validator: validateWeight,
              ),
              const SizedBox(height: 20),
              BuildShopSection(
                controller: shopNameController,
              ),
              const SizedBox(height: 20),
              BuildNotesSection(
                controller: notesController,
              ),
              const SizedBox(height: 30),
              BuildPricingSection(
                onPricingChanged: (pricing) {
                  _pricing = pricing;
                },
              ),
              const SizedBox(height: 20),
              JevButton(
                label: 'Save Item',
                loading: _saving,
                onPressed: _save,
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
