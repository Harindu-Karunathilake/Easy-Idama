/// Cloud Storage layout (must match storage.rules).
class StoragePaths {
  StoragePaths._();

  static String listingPhoto(String uid, String listingId, String fileName) =>
      'listings/$uid/$listingId/$fileName';

  static String privateDocument(String uid, String listingId, String fileName) =>
      'private/$uid/$listingId/$fileName';

  static String avatar(String uid, String fileName) => 'avatars/$uid/$fileName';

  static String contentTypeFor(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'heif':
        return 'image/heif';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'image/jpeg';
    }
  }

  static String extensionOf(String fileName, {String fallback = 'jpg'}) {
    final parts = fileName.split('.');
    if (parts.length < 2) return fallback;
    final ext = parts.last.toLowerCase();
    return ext.length > 5 ? fallback : ext;
  }
}
