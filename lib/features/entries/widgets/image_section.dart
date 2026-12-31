import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:jevvels/core/ui/ui.dart';

typedef ImagesChanged = void Function(File? billImage, File? itemImage);

class BuildImageSection extends StatefulWidget {
  final File? billImage;
  final File? itemImage;

  /// The photos already saved with the entry, shown until new ones are picked.
  final File? savedBill;
  final File? savedItem;
  final ImagesChanged? onImagesChanged;
  const BuildImageSection(
      {super.key,
      this.billImage,
      this.itemImage,
      this.savedBill,
      this.savedItem,
      this.onImagesChanged});

  @override
  State<BuildImageSection> createState() => _BuildImageSectionState();
}

class _BuildImageSectionState extends State<BuildImageSection> {
  File? billImage;
  File? itemImage;
  final picker = ImagePicker();

  void _notifyParent() {
    if (widget.onImagesChanged != null) {
      widget.onImagesChanged!(billImage, itemImage);
    }
  }

  @override
  void didUpdateWidget(covariant BuildImageSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If parent changes the image, update local state
    if (widget.billImage != billImage || widget.itemImage != itemImage) {
      setState(() {
        billImage = widget.billImage;
        itemImage = widget.itemImage;
      });
    }
  }

  Future<void> pickImage(bool isBill, {bool fromCamera = false}) async {
    final picked = await picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    );
    if (picked != null) {
      setState(() {
        if (isBill) {
          billImage = File(picked.path);
        } else {
          itemImage = File(picked.path);
        }
        _notifyParent();
      });
    }
  }

  Widget _buildImageUploader(String label, bool isBill, File? image) {
    final colors = context.jevColors;
    final box = BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(JevRadius.field),
      border: Border.all(color: colors.accent),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.jevText.heading),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => pickImage(isBill, fromCamera: false),
                child: Container(
                  height: 100,
                  decoration: box,
                  child: Center(
                    child: image == null
                        ? Icon(Icons.upload, color: colors.accentText)
                        : Image.file(image, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => pickImage(isBill, fromCamera: true),
              child: Container(
                height: 100,
                width: 60,
                decoration: box,
                child: Icon(Icons.camera_alt, color: colors.accentText),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    billImage = widget.billImage;
    itemImage = widget.itemImage;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        
        _buildImageUploader('Upload Item Image', false, itemImage ?? widget.savedItem),
        const SizedBox(height: 15),
        _buildImageUploader('Upload Bill Image', true, billImage ?? widget.savedBill),
      ],
    );
  }
}
