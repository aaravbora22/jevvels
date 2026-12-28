import 'dart:io';

import 'package:flutter/material.dart';
import 'package:jevvels/new_entry/utils/build_category_section.dart';
import 'package:jevvels/new_entry/utils/build_image_section.dart';
import 'package:jevvels/new_entry/utils/build_metals_section.dart';
import 'package:jevvels/new_entry/utils/build_notes_section.dart';
import 'package:jevvels/new_entry/utils/build_pricing_section.dart';
import 'package:jevvels/new_entry/utils/build_shop_section.dart';
import 'package:jevvels/new_entry/utils/validators.dart';
import 'package:jevvels/powersync/powersync_connector.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jevvels/ui/ui.dart';

class JewelryFormPage extends StatefulWidget {
  const JewelryFormPage({super.key});

  @override
  State<JewelryFormPage> createState() => _JewelryFormPageState();
}

class _JewelryFormPageState extends State<JewelryFormPage> {
  final _uuid = Uuid();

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
  String? _billImageId;
  File? _itemImage;
  String? _itemImageId;

  List<Map<String, dynamic>> _metals = [
    {
      "metal": null,
      "weight": null,
      "is_karat": true,
      "karat": null,
      "purity": null,
    }
  ];

  String? _shopName;
  String? _notes;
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

  Future<void> _cleanupTempImages() async {
    try {
      final storage = Supabase.instance.client.storage.from('images');

      // 🔹 Clean up bill image if present
      if (_billImageId != null) {
        // Get remote path from bill_images
        final rows = await db.execute(
          'SELECT path FROM bill_images WHERE id = ?',
          [_billImageId],
        );
        final billPath = rows.isNotEmpty ? rows.first['path'] as String? : null;

        // Delete from Supabase Storage
        if (billPath != null && billPath.isNotEmpty) {
          try {
            await storage.remove([billPath]);
          } catch (e) {
            print('⚠️ Error deleting bill image from storage: $e');
          }
        }

        // Delete from attachments_queue (so it doesn't try to upload later)
        await db.execute(
          'DELETE FROM attachments_queue WHERE id = ?',
          [_billImageId],
        );

        // Delete from bill_images table
        await db.execute(
          'DELETE FROM bill_images WHERE id = ?',
          [_billImageId],
        );
      }

      // 🔹 Clean up item image if present
      if (_itemImageId != null) {
        final rows = await db.execute(
          'SELECT path FROM item_images WHERE id = ?',
          [_itemImageId],
        );
        final itemPath = rows.isNotEmpty ? rows.first['path'] as String? : null;

        if (itemPath != null && itemPath.isNotEmpty) {
          try {
            await storage.remove([itemPath]);
          } catch (e) {
            print('⚠️ Error deleting item image from storage: $e');
          }
        }

        await db.execute(
          'DELETE FROM attachments_queue WHERE id = ?',
          [_itemImageId],
        );

        await db.execute(
          'DELETE FROM item_images WHERE id = ?',
          [_itemImageId],
        );
      }

      // Clear local state
      if (mounted) {
        setState(() {
          _billImage = null;
          _billImageId = null;
          _itemImage = null;
          _itemImageId = null;
        });
      }
    } catch (e, st) {
      print('❌ Error during _cleanupTempImages: $e');
      print(st);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Entry'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              // 🔹 Clean up any temp images first
              await _cleanupTempImages();

              if (!mounted) return;
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => const Dashboard()),
              );
            },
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
                    if (ok) {
                      final billId = _uuid.v4();

                      // Save the file before the record that points to it
                      final remotePath = await photoUploads.savePhoto(
                          bill, billId, AttachmentSyncQueue.billsFolder);
                      await db.execute(
                        'INSERT INTO bill_images (id, path) VALUES (?, ?)',
                        [billId, remotePath],
                      );

                      if (!mounted) return;
                      setState(() {
                        _billImage = bill;
                        _billImageId = billId;
                      });
                    } else {
                      setState(() {
                        _billImage = null;
                        _billImageId = null;
                      });
                    }
                  }
                  // Item image logic (only if it's a new file)
                  if (item != null && item.path != _itemImage?.path) {
                    final ok = await _confirmUploadDialog();
                    if (ok) {
                      final itemId = _uuid.v4();

                      // Save the file before the record that points to it
                      final remotePath = await photoUploads.savePhoto(
                          item, itemId, AttachmentSyncQueue.itemsFolder);
                      await db.execute(
                        'INSERT INTO item_images (id, path) VALUES (?, ?)',
                        [itemId, remotePath],
                      );

                      if (!mounted) return;
                      setState(() {
                        _itemImage = item;
                        _itemImageId = itemId;
                      });
                    } else {
                      setState(() {
                        _itemImage = null;
                        _itemImageId = null;
                      });
                    }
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
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                controller: totalWeightController,
                validator: validateWeight,
              ),
              const SizedBox(height: 20),
              BuildShopSection(
                controller: shopNameController,
                onShopChanged: (shop) {
                  _shopName = shop;
                },
              ),
              const SizedBox(height: 20),
              BuildNotesSection(
                controller: notesController,
                onNotesChanged: (notes) {
                  _notes = notes;
                },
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
                onPressed: () async {
                  if (!_validateForm()) return;
                  final user = Supabase.instance.client.auth.currentUser;
                  if (user == null) {
                    showJevMessage(context, 'User not logged in!', error: true);
                    return;
                  }

                  final userId = user.id;
                  final uuid = Uuid();
                  final jewelryItemId = uuid.v4();

                  // category lookup/insert
                  final customCategory = _customCategoryController.text.trim();
                  final categoryName =
                      _selectedCategory == 'Other' && customCategory.isNotEmpty
                          ? customCategory
                          : _selectedCategory;
                  String categoryId;
                  final catRes = await db.execute(
                      'SELECT id FROM categories WHERE name = ?',
                      [categoryName]);
                  if (catRes.isNotEmpty) {
                    categoryId = catRes.first['id'];
                  } else {
                    categoryId = uuid.v4();
                    await db.execute(
                      'INSERT INTO categories (id, name) VALUES (?, ?)',
                      [categoryId, categoryName],
                    );
                  }

                  // shop lookup/insert
                  final shopName = _shopName ?? '';
                  String shopId;
                  final shopRes = await db.execute(
                      'SELECT id FROM shops WHERE name = ?', [shopName]);
                  if (shopRes.isNotEmpty) {
                    shopId = shopRes.first['id'];
                  } else {
                    shopId = uuid.v4();
                    await db.execute(
                      'INSERT INTO shops (id, name) VALUES (?, ?)',
                      [shopId, shopName],
                    );
                  }

                  // insert jewelry_item
                  await db.execute(
                    '''
                    INSERT INTO jewelry_items (
                      id, user_id, category_id, shop_id,
                      total_weight, bill_images_id, item_images_id, notes
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    ''',
                    [
                      jewelryItemId,
                      userId,
                      categoryId,
                      shopId,
                      double.tryParse(totalWeightController.text) ?? 0.0,
                      _billImageId,
                      _itemImageId,
                      _notes ?? '',
                    ],
                  );

                  // metals
                  for (final metal in _metals) {
                    await db.execute(
                      '''
                      INSERT INTO metals (
                        id, jewelry_item_id, type, weight, karat, purity, user_id
                      ) VALUES (?, ?, ?, ?, ?, ?, ?)
                      ''',
                      [
                        uuid.v4(),
                        jewelryItemId,
                        metal["metal"],
                        metal["weight"] != null
                            ? double.tryParse(metal["weight"].toString())
                            : null,
                        metal["karat"] != null
                            ? int.tryParse(metal["karat"].toString())
                            : null,
                        metal["purity"] != null
                            ? int.tryParse(metal["purity"].toString())
                            : null,
                        userId.toString(),
                      ],
                    );
                  }
                  // pricing details
                  if (_pricing != null) {
                    await db.execute(
                      '''
                      INSERT INTO pricing_details (
                        id, jewelry_item_id, total_price, making_cost, precious_metals_rate
                      ) VALUES (?, ?, ?, ?, ?)
                      ''',
                      [
                        uuid.v4(),
                        jewelryItemId,
                        double.tryParse(_pricing!['totalPrice'] ?? '0') ?? 0.0,
                        double.tryParse(_pricing!['makingCost'] ?? '0') ?? 0.0,
                        double.tryParse(_pricing!['metalRate'] ?? '0') ?? 0.0,
                      ],
                    );
                  }

                  showJevMessage(context, 'Entry saved!');
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const Dashboard()),
                  );
                },
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
