import 'package:flutter/material.dart';

import 'colors.dart';

/// A small photo that opens full size when tapped.
class JevPhotoThumb extends StatelessWidget {
  final Future<String?> url;

  /// Shown when there is no photo.
  final IconData emptyIcon;

  const JevPhotoThumb({super.key, required this.url, required this.emptyIcon});

  static const _size = 90.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    Widget box([IconData? icon]) => Container(
          width: _size,
          height: _size,
          color: colors.chip,
          child: icon == null
              ? null
              : Icon(icon, color: colors.textMuted, size: 40),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FutureBuilder<String?>(
        future: url,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return box();
          final url = snapshot.data;
          if (url == null) return box(emptyIcon);

          return GestureDetector(
            onTap: () => _showFullPhoto(context, url),
            child: Image.network(
              url,
              width: _size,
              height: _size,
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

Future<void> _showFullPhoto(BuildContext context, String url) {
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
                    child: Image.network(url, fit: BoxFit.contain),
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
