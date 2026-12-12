import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/issue_details_colors.dart';

class PhotoSource {
  const PhotoSource({this.url = '', this.bytes, this.assetPath = ''});

  final String url;
  final Uint8List? bytes;
  final String assetPath;

  bool get hasImage =>
      (bytes != null && bytes!.isNotEmpty) ||
      url.isNotEmpty ||
      assetPath.isNotEmpty;
}

class PhotoBox extends StatelessWidget {
  const PhotoBox(this.url, {super.key, this.bytes, this.assetPath = ''});

  final String url;
  final Uint8List? bytes;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: DetailColors.surfaceVariant,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        size: 30,
        color: DetailColors.tertiary,
      ),
    );
    if (bytes != null && bytes!.isNotEmpty) {
      return Image.memory(
        bytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    if (assetPath.isNotEmpty) {
      return Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    if (url.isEmpty || url.startsWith('mock://')) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

void openPhotoLightbox(BuildContext context, PhotoSource photo) {
  if (!photo.hasImage) return;
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (ctx) => Stack(
      children: [
        Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: PhotoBox(
              photo.url,
              bytes: photo.bytes,
              assetPath: photo.assetPath,
            ),
          ),
        ),
        Positioned(
          top: 44,
          right: 16,
          child: Material(
            color: Colors.white.withValues(alpha: 0.18),
            shape: const CircleBorder(),
            child: IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

class PhotosTab extends StatelessWidget {
  const PhotosTab({
    super.key,
    required this.photos,
    required this.onAddPhoto,
    this.onTakePhoto,
    this.onUploadPhoto,
  });

  final List<PhotoSource> photos;
  final VoidCallback onAddPhoto;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onUploadPhoto;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: DetailColors.surfaceVariant,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              size: 32,
              color: DetailColors.secondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'No photos yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: DetailColors.neutral,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Attach a photo to document this repair.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, color: DetailColors.secondary),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onTakePhoto ?? onAddPhoto,
                    icon: const Icon(Icons.camera_alt_outlined, size: 19),
                    label: const Text('Camera'),
                    style: FilledButton.styleFrom(
                      backgroundColor: DetailColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onUploadPhoto ?? onAddPhoto,
                    icon: const Icon(Icons.upload_rounded, size: 19),
                    label: const Text('Upload'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DetailColors.primary,
                      backgroundColor: DetailColors.card,
                      side: const BorderSide(
                        color: DetailColors.primaryBorder,
                        width: 1.4,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final photo in photos)
          GestureDetector(
            onTap: () => openPhotoLightbox(context, photo),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PhotoBox(photo.url, bytes: photo.bytes),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.zoom_in_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        InkWell(
          onTap: onAddPhoto,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: DetailColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DetailColors.primaryBorder, width: 1.4),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 26,
                  color: DetailColors.primary,
                ),
                SizedBox(height: 8),
                Text(
                  'Add photo',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: DetailColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
