import 'package:flutter_test/flutter_test.dart';

import 'package:eyeflow/utils/product_image.dart';

void main() {
  test('Product image validation accepts jpg png and webp under 5 MB', () {
    expect(
      () => validateProductImage(
        bytes: List<int>.filled(12, 1),
        mimeType: 'image/jpeg',
        fileName: 'flour.jpg',
      ),
      returnsNormally,
    );
    expect(
      () => validateProductImage(
        bytes: List<int>.filled(12, 1),
        mimeType: 'image/png',
        fileName: 'flour.png',
      ),
      returnsNormally,
    );
    expect(
      () => validateProductImage(
        bytes: List<int>.filled(12, 1),
        mimeType: 'image/webp',
        fileName: 'flour.webp',
      ),
      returnsNormally,
    );
  });

  test('Product image validation rejects other types and oversized files', () {
    expect(
      () => validateProductImage(
        bytes: List<int>.filled(12, 1),
        mimeType: 'image/gif',
        fileName: 'flour.gif',
      ),
      throwsA(isA<ProductImageException>()),
    );
    expect(
      () => validateProductImage(
        bytes: List<int>.filled(productImageMaxBytes + 1, 1),
        mimeType: 'image/jpeg',
        fileName: 'flour.jpg',
      ),
      throwsA(isA<ProductImageException>()),
    );
  });
}
