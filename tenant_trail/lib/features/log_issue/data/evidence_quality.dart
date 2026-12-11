import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

enum EvidenceQuality { dark, lowDetail }

/// Checks a small, on-device preview. An unreadable preview leaves the
/// standard image picker and upload path available.
Future<EvidenceQuality?> checkEvidenceQuality(XFile file) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      await file.readAsBytes(),
    );
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final codec = await descriptor.instantiateCodec(
          targetWidth: descriptor.width >= descriptor.height
              ? math.min(descriptor.width, 128)
              : null,
          targetHeight: descriptor.height > descriptor.width
              ? math.min(descriptor.height, 128)
              : null,
        );
        try {
          final frame = await codec.getNextFrame();
          final image = frame.image;
          try {
            final bytes = await image.toByteData();
            if (bytes == null) return null;
            return _measure(
              bytes.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
              image.width,
              image.height,
            );
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  } catch (_) {
    return null;
  }
}

EvidenceQuality? _measure(List<int> rgba, int width, int height) {
  if (width < 8 || height < 8) return null;
  final gray = List<double>.generate(width * height, (i) {
    final offset = i * 4;
    return 0.2126 * rgba[offset] +
        0.7152 * rgba[offset + 1] +
        0.0722 * rgba[offset + 2];
  });
  final brightness = gray.reduce((a, b) => a + b) / gray.length;
  final darkPixels = gray.where((pixel) => pixel < 60).length;
  if (brightness < 45 && darkPixels / gray.length > 0.8) {
    return EvidenceQuality.dark;
  }

  var transitions = 0.0;
  for (var y = 1; y < height; y++) {
    for (var x = 1; x < width; x++) {
      final index = y * width + x;
      transitions +=
          (gray[index] - gray[index - 1]).abs() +
          (gray[index] - gray[index - width]).abs();
    }
  }
  final averageEdge = transitions / (2 * (width - 1) * (height - 1));
  return averageEdge < 2.4 ? EvidenceQuality.lowDetail : null;
}
