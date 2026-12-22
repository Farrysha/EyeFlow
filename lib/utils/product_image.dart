const productImageBucket = 'product-images';
const productImageMaxBytes = 5 * 1024 * 1024;
const productImageMimeTypes = {'image/jpeg', 'image/png', 'image/webp'};

class ProductImageException implements Exception {
  ProductImageException(this.message);

  final String message;

  @override
  String toString() => message;
}

String normalizeProductImageMime(String? mimeType, String fileName) {
  final mime = mimeType?.trim().toLowerCase();
  if (mime == 'image/jpg') return 'image/jpeg';
  if (mime != null && productImageMimeTypes.contains(mime)) return mime;

  final name = fileName.toLowerCase();
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  return mime ?? '';
}

String productImageExtension(String mimeType) {
  return switch (mimeType) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
}

void validateProductImage({
  required List<int> bytes,
  required String mimeType,
  required String fileName,
}) {
  if (bytes.isEmpty) {
    throw ProductImageException('The selected image is empty.');
  }
  if (bytes.length > productImageMaxBytes) {
    throw ProductImageException('Images must be 5 MB or smaller.');
  }
  final mime = normalizeProductImageMime(mimeType, fileName);
  if (!productImageMimeTypes.contains(mime)) {
    throw ProductImageException('Use a JPG, JPEG, PNG, or WebP image.');
  }
}
