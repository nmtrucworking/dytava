import 'package:flutter/services.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_session.dart';
import 'ocr_image_preprocessor.dart';

/// Explicit benchmark build candidate. Missing/wrong artifacts fail visibly;
/// production keeps ML Kit until a measured model-selection decision is made.
final class PaddleOcrRecognitionAdapter implements OcrRecognitionPort {
  const PaddleOcrRecognitionAdapter({this.variant = 'tiny'});
  final String variant;
  static const _channel = MethodChannel('dytava/ocr/inference');
  @override
  String get engineId => 'paddle-pp-ocrv6-$variant-onnx';
  @override
  Future<OcrProcessedImage> preprocess(
    Uint8List bytes,
    OcrPreprocessSettings settings,
  ) => OcrImagePreprocessor.process(bytes, settings);
  @override
  Future<List<OcrToken>> recognize(OcrProcessedImage image) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'recognize',
      {'engineId': engineId, 'png': image.pngBytes},
    );
    if (result == null || result['engineId'] != engineId) {
      throw StateError('Paddle OCR model binding mismatch');
    }
    return [
      for (final token in result['tokens'] as List)
        OcrToken(
          text: token['text'] as String,
          confidence: (token['confidence'] as num).toDouble(),
          lineIndex: token['lineIndex'] as int?,
          polygon: [
            for (final p in token['polygon'] as List)
              OcrPoint((p[0] as num).toDouble(), (p[1] as num).toDouble()),
          ],
        ),
    ];
  }

  Future<void> release() => _channel.invokeMethod<void>('release');
}
