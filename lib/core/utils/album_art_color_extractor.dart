import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Extracts a dominant [Color] from raw image bytes, entirely on-device -
/// no network call, no third-party palette package.
///
/// This is a **simplified dominant-color sampler**, not a full Material
/// "Palette" algorithm (which does color-space bucketing/quantization).
/// It decodes the image, downsamples it to a small grid, and averages
/// pixel values - good enough for a dynamic accent/background color
/// behind album art, cheap enough to run per-track without noticeable
/// lag. If a richer palette (vibrant/muted/dark-vibrant swatches like
/// Android's Palette API) is needed later, that's a deliberate, separate
/// addition - flagging the tradeoff here rather than overclaiming.
abstract final class AlbumArtColorExtractor {
  static const int _sampleGridSize = 8;

  static Future<Color> extractDominantColor(Uint8List imageBytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(
      imageBytes,
      targetWidth: _sampleGridSize,
      targetHeight: _sampleGridSize,
    );
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ui.Image image = frame.image;

    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    image.dispose();

    if (byteData == null) return Colors.grey;

    int rTotal = 0;
    int gTotal = 0;
    int bTotal = 0;
    int pixelCount = 0;

    final Uint8List bytes = byteData.buffer.asUint8List();
    for (int i = 0; i + 3 < bytes.length; i += 4) {
      rTotal += bytes[i];
      gTotal += bytes[i + 1];
      bTotal += bytes[i + 2];
      pixelCount++;
    }

    if (pixelCount == 0) return Colors.grey;

    return Color.fromARGB(
      255,
      rTotal ~/ pixelCount,
      gTotal ~/ pixelCount,
      bTotal ~/ pixelCount,
    );
  }
}
