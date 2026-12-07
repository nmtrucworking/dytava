import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../domain/ocr_models.dart';
import '../domain/ocr_session.dart';
import '../domain/projective_transform.dart';

/// Step 2 of the OCR pipeline:
/// - Decode with pixel ceiling guard (INP-ERR-004: max 12 MP)
/// - Apply EXIF orientation (`bakeOrientation`)
/// - Apply clockwise 90° quarter turns
/// - Apply perspective rectification / crop (`copyRectify`) with exact
///   invertible coordinate mapping back to `oriented_image_pixels`
/// - Optionally enhance contrast for crisp text & Vietnamese diacritics
abstract final class OcrImagePreprocessor {
  static const maxPixels = 12 * 1000 * 1000; // 12 MP ceiling (INP-ADR-004)

  /// Enlarge small table text for recognition, without resampling the review
  /// preview. The recognizer maps its tokens back to the original processed
  /// coordinates. Keep both a side limit and the existing pixel ceiling.
  static Future<OcrProcessedImage> enhanceSmallText(OcrProcessedImage image) {
    final g = image.geometry;
    if (math.max(g.outputWidth, g.outputHeight) > 1600 ||
        g.outputWidth * g.outputHeight * 4 > maxPixels) {
      return Future.value(image);
    }
    return Isolate.run(() {
      final source = img.decodePng(image.pngBytes)!;
      final scaled = img.copyResize(
        source,
        width: source.width * 2,
        height: source.height * 2,
        interpolation: img.Interpolation.cubic,
      );
      return OcrProcessedImage(
        pngBytes: Uint8List.fromList(img.encodePng(scaled)),
        geometry: OcrGeometry(
          orientedWidth: g.orientedWidth,
          orientedHeight: g.orientedHeight,
          quarterTurns: g.quarterTurns,
          flipHorizontal: g.flipHorizontal,
          flipVertical: g.flipVertical,
          corners: g.corners,
          outputWidth: scaled.width,
          outputHeight: scaled.height,
          warp: g.warp,
        ),
      );
    });
  }

  static Future<OcrProcessedImage> cropCell(
    OcrProcessedImage image,
    OcrBox box,
  ) => Isolate.run(() {
    final decoded = img.decodePng(image.pngBytes)!;
    final left = box.left.floor().clamp(0, decoded.width - 1);
    final top = box.top.floor().clamp(0, decoded.height - 1);
    final right = box.right.ceil().clamp(left + 1, decoded.width);
    final bottom = box.bottom.ceil().clamp(top + 1, decoded.height);
    final crop = img.copyCrop(
      decoded,
      x: left,
      y: top,
      width: right - left,
      height: bottom - top,
    );
    return OcrProcessedImage(
      pngBytes: Uint8List.fromList(img.encodePng(crop)),
      geometry: OcrGeometry(
        orientedWidth: crop.width,
        orientedHeight: crop.height,
        quarterTurns: 0,
        corners: [
          const OcrPoint(0, 0),
          OcrPoint(crop.width - 1, 0),
          OcrPoint(crop.width - 1, crop.height - 1),
          OcrPoint(0, crop.height - 1),
        ],
        outputWidth: crop.width,
        outputHeight: crop.height,
      ),
    );
  });

  static Future<OcrProcessedImage> process(
    Uint8List rawBytes,
    OcrPreprocessSettings settings,
  ) {
    if (kIsWeb) {
      return Future.value(_processSync(rawBytes, settings));
    }
    return Isolate.run(() => _processSync(rawBytes, settings));
  }

  static OcrProcessedImage processSync(
    Uint8List rawBytes,
    OcrPreprocessSettings settings,
  ) => _processSync(rawBytes, settings);

  static OcrProcessedImage _processSync(
    Uint8List rawBytes,
    OcrPreprocessSettings settings,
  ) {
    if (rawBytes.isEmpty) {
      throw const FormatException('INP-ERR-004: Tệp ảnh rỗng.');
    }
    // Read dimensions before allocating a decoded pixel buffer.
    // Check PNG/JPEG directly so Dart AOT tree-shakes unused image decoders
    // (GIF, BMP, TIFF, WebP, EXR, PSD, etc.) out of libapp.so.
    final img.Decoder decoder;
    final pngDecoder = img.PngDecoder();
    if (pngDecoder.isValidFile(rawBytes)) {
      decoder = pngDecoder;
    } else {
      final jpegDecoder = img.JpegDecoder();
      if (jpegDecoder.isValidFile(rawBytes)) {
        decoder = jpegDecoder;
      } else {
        throw const FormatException('INP-ERR-004: Chỉ hỗ trợ ảnh PNG/JPEG.');
      }
    }
    final info = decoder.startDecode(rawBytes);
    if (info == null ||
        info.width <= 0 ||
        info.height <= 0 ||
        info.width * info.height > maxPixels) {
      throw const FormatException(
        'INP-ERR-004: Ảnh không hợp lệ hoặc vượt trần 12 MP.',
      );
    }
    final decoded = decoder.decodeFrame(0);
    if (decoded == null) {
      throw const FormatException(
        'INP-ERR-004: Không giải mã được định dạng ảnh (chỉ hỗ trợ PNG/JPEG).',
      );
    }
    final oriented = img.bakeOrientation(decoded);
    final orientedWidth = oriented.width;
    final orientedHeight = oriented.height;
    if (orientedWidth <= 0 ||
        orientedHeight <= 0 ||
        orientedWidth * orientedHeight > maxPixels) {
      throw FormatException(
        'INP-ERR-004: Kích thước ảnh ($orientedWidth×$orientedHeight) vượt trần 12 MP.',
      );
    }

    final turns = settings.quarterTurns % 4;
    var rotated = switch (turns) {
      1 => img.copyRotate(oriented, angle: 90),
      2 => img.copyRotate(oriented, angle: 180),
      3 => img.copyRotate(oriented, angle: 270),
      _ => oriented,
    };

    if (settings.flipHorizontal && settings.flipVertical) {
      rotated = img.flip(rotated, direction: img.FlipDirection.both);
    } else if (settings.flipHorizontal) {
      rotated = img.flip(rotated, direction: img.FlipDirection.horizontal);
    } else if (settings.flipVertical) {
      rotated = img.flip(rotated, direction: img.FlipDirection.vertical);
    }

    final rw = rotated.width.toDouble();
    final rh = rotated.height.toDouble();
    final defaultCorners = <OcrPoint>[
      const OcrPoint(0, 0),
      OcrPoint(rw - 1, 0),
      OcrPoint(rw - 1, rh - 1),
      OcrPoint(0, rh - 1),
    ];

    final corners =
        _sanitizeCorners(settings.corners, rw, rh) ?? defaultCorners;
    final isFullFrame = _isFullFrame(corners, rw, rh);

    img.Image working;
    if (isFullFrame) {
      working = rotated;
    } else {
      final topW = _distance(corners[0], corners[1]);
      final bottomW = _distance(corners[3], corners[2]);
      final leftH = _distance(corners[0], corners[3]);
      final rightH = _distance(corners[1], corners[2]);
      final outW = math.max(16, ((topW + bottomW) / 2).round());
      final outH = math.max(16, ((leftH + rightH) / 2).round());
      if (outW * outH > maxPixels) {
        throw const FormatException(
          'INP-ERR-004: Ảnh hiệu chỉnh vượt trần 12 MP.',
        );
      }
      final target = img.Image(
        width: outW,
        height: outH,
        numChannels: rotated.numChannels,
      );
      final homography = OcrProjectiveTransform(corners);
      for (var y = 0; y < outH; y++) {
        for (var x = 0; x < outW; x++) {
          final p = homography.map(x / (outW - 1), y / (outH - 1));
          target.setPixel(
            x,
            y,
            rotated.getPixelInterpolate(
              p.x,
              p.y,
              interpolation: img.Interpolation.linear,
            ),
          );
        }
      }
      working = target;
    }

    if (settings.enhanceContrast) {
      working = img.adjustColor(working, contrast: 1.18);
    }

    final geometry = OcrGeometry(
      orientedWidth: orientedWidth,
      orientedHeight: orientedHeight,
      quarterTurns: turns,
      flipHorizontal: settings.flipHorizontal,
      flipVertical: settings.flipVertical,
      corners: corners,
      outputWidth: working.width,
      outputHeight: working.height,
      warp: isFullFrame ? OcrWarp.bilinear : OcrWarp.projective,
    );

    return OcrProcessedImage(
      pngBytes: Uint8List.fromList(img.encodePng(working)),
      geometry: geometry,
    );
  }

  static List<OcrPoint>? _sanitizeCorners(
    List<OcrPoint>? corners,
    double width,
    double height,
  ) {
    if (corners == null || corners.length != 4) return null;
    for (final p in corners) {
      if (!p.x.isFinite || !p.y.isFinite) {
        throw const FormatException(
          'INP-ERR-014: Tọa độ vùng cắt không hợp lệ.',
        );
      }
    }
    final clamped = [
      for (final p in corners)
        OcrPoint(
          p.x.clamp(0.0, math.max(0.0, width - 1)),
          p.y.clamp(0.0, math.max(0.0, height - 1)),
        ),
    ];
    double cross(OcrPoint a, OcrPoint b, OcrPoint c) =>
        (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
    final turns = [
      for (var i = 0; i < 4; i++)
        cross(clamped[i], clamped[(i + 1) % 4], clamped[(i + 2) % 4]),
    ];
    if (turns.any((v) => v.abs() < 1) ||
        !(turns.every((v) => v > 0) || turns.every((v) => v < 0))) {
      throw const FormatException(
        'INP-ERR-014: Vùng cắt phải là tứ giác lồi, không giao nhau.',
      );
    }
    return clamped;
  }

  static bool _isFullFrame(List<OcrPoint> c, double w, double h) =>
      (c[0].x).abs() < 0.5 &&
      (c[0].y).abs() < 0.5 &&
      (c[1].x - (w - 1)).abs() < 0.5 &&
      (c[1].y).abs() < 0.5 &&
      (c[2].x - (w - 1)).abs() < 0.5 &&
      (c[2].y - (h - 1)).abs() < 0.5 &&
      (c[3].x).abs() < 0.5 &&
      (c[3].y - (h - 1)).abs() < 0.5;

  static double _distance(OcrPoint a, OcrPoint b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}
