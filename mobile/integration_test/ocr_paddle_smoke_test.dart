import 'dart:convert';
import 'package:dytava/ocr/domain/ocr_models.dart';
import 'package:dytava/ocr/infrastructure/paddle_ocr_adapter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('bundled PP-OCRv6 Tiny runs locally with source polygons', (
    tester,
  ) async {
    final bytes = base64Decode(
      const String.fromEnvironment('OCR_IMAGE_BASE64'),
    );
    const adapter = PaddleOcrRecognitionAdapter();
    addTearDown(adapter.release);
    final image = await adapter.preprocess(
      bytes,
      const OcrPreprocessSettings(),
    );
    const channel = MethodChannel('dytava/ocr/inference');
    final result = await channel.invokeMapMethod<String, dynamic>('recognize', {
      'engineId': adapter.engineId,
      'png': image.pngBytes,
    });
    expect(result!['engineId'], adapter.engineId);
    final tokens = result['tokens'] as List;
    expect(tokens, isNotEmpty);
    for (final token in tokens) {
      expect(token['polygon'], hasLength(4));
      expect(token['text'], isA<String>());
    }
    final structure = await channel.invokeMapMethod<String, dynamic>(
      'structure',
      {'png': image.pngBytes},
    );
    expect(structure!['engineId'], 'slanet-plus-onnx');
    expect(structure['tokens'], isNotEmpty);
    expect(structure['polygons'], isNotEmpty);
    // ignore: avoid_print
    print('DYTAVA_SLANET_EVIDENCE:${jsonEncode(structure)}');
    // Measured inference evidence; not a claim of table or cell accuracy.
    // ignore: avoid_print
    print('DYTAVA_PADDLE_EVIDENCE:${jsonEncode(result)}');
  });
}
