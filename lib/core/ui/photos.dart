import 'dart:io';

import 'package:flutter/material.dart';

import 'package:jevvels/core/ui/colors.dart';

/// A small photo that opens full size when tapped.
class JevPhotoThumb extends StatelessWidget {
  /// Null when there is no photo, an error when it can't be loaded.
  final Future<File?>? photo;

  /// Shown when there is no photo.
  final IconData emptyIcon;

  final double size;

  const JevPhotoThumb({
    super.key,
    required this.photo,
    required this.emptyIcon,
    this.size = 90,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    Widget box([IconData? icon]) => Container(
          width: size,
          height: size,
          color: colors.chip,
          child: icon == null
              ? null
              : Icon(icon, color: colors.textMuted, size: size * 0.44),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FutureBuilder<File?>(
        future: photo,
        builder: (context, snapshot) {
          if (snapshot.hasError) return box(Icons.cloud_off);
          final photo = snapshot.data;
          if (photo == null) {
            return snapshot.connectionState == ConnectionState.waiting
                ? box()
                : box(emptyIcon);
          }

          return GestureDetector(
            onTap: () => _showFullPhoto(context, photo),
            child: Image.file(
              photo,
              width: size,
              height: size,
              cacheWidth:
                  (size * 2 * MediaQuery.devicePixelRatioOf(context)).round(),
              fit: BoxFit.cover,
              frameBuilder: (_, photo, frame, wasReady) =>
                  frame == null && !wasReady ? box() : photo,
              errorBuilder: (_, __, ___) => box(Icons.broken_image),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _showFullPhoto(BuildContext context, File photo) {
  final screen = MediaQuery.sizeOf(context);
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: screen.width * 0.9,
          height: screen.height * 0.7,
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4,
                    child: Image.file(photo, fit: BoxFit.contain),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
