final class OcrResourceBudget {
  const OcrResourceBudget({
    this.maxTokens = 30000,
    this.maxCells = 20000,
    this.maxEncodedBytes = 40 * 1024 * 1024,
    this.timeout = const Duration(seconds: 30),
  });
  final int maxTokens, maxCells, maxEncodedBytes;
  final Duration timeout;

  void checkInput(int bytes) {
    if (bytes > maxEncodedBytes) {
      throw StateError('Ảnh vượt ngân sách bộ nhớ OCR.');
    }
  }

  void checkTokens(int count) {
    if (count > maxTokens) {
      throw StateError('Quá nhiều ký tự OCR; hãy chọn vùng bảng nhỏ hơn.');
    }
  }

  void checkCells(int count) {
    if (count > maxCells) {
      throw StateError('Bảng quá lớn; hãy chọn vùng bảng nhỏ hơn.');
    }
  }
}
