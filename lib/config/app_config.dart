/// App-wide settings. Values marked LAUNCH must be checked before release
/// (see docs/LAUNCH_CHECKLIST.md).
class AppConfig {
  AppConfig._();

  static const appName = 'Easy Idama';

  /// Must match FUNCTIONS_REGION in functions/.env.
  static const functionsRegion = 'asia-south1';

  /// LAUNCH: a mailbox you monitor.
  static const supportEmail = 'support@easyidama.lk';

  /// LAUNCH: host docs/privacy-policy.md and docs/terms-of-service.md
  /// publicly (Firebase Hosting, GitHub Pages or your website) and put the
  /// URLs here. Google Play also needs the privacy policy URL.
  static const privacyPolicyUrl =
      'https://github.com/Harindu-Karunathilake/Easy-Idama/blob/main/docs/privacy-policy.md';
  static const termsUrl = 'https://github.com/Harindu-Karunathilake/Easy-Idama/blob/main/docs/terms-of-service.md';

  /// OpenStreetMap tiles. LAUNCH: OSM's public tile server is for light use
  /// only; switch to a commercial provider (MapTiler, Stadia, Thunderforest)
  /// once traffic grows.
  static const mapTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const mapUserAgentPackage = 'lk.easyidama.app';
  static const mapAttribution = '© OpenStreetMap contributors';

  /// Shown until config/public.verificationFeeLkr loads. The server always
  /// charges its own value.
  static const defaultVerificationFeeLkr = 2500;

  /// Must match DEFAULT_DEED_CHECK_FEE in functions/src/market.js.
  static const int defaultDeedCheckFeeLkr = 7500;

  /// GitHub repository whose Releases carry the APK (see
  /// .github/workflows/release.yml). Must be public for update checks.
  static const githubRepo = 'Harindu-Karunathilake/Easy-Idama';
  static const githubReleasesPage = 'https://github.com/$githubRepo/releases/latest';

  static const playStoreUrl = 'https://play.google.com/store/apps/details?id=lk.easyidama.app';

  /// Firebase Hosting site that serves share links (`/l/<listingId>`) with a
  /// link preview card. Must match SHARE_BASE_URL in functions/.
  static const shareBaseUrl = 'https://easy-idama-1234.web.app';

  /// Public link for a listing; social apps show it as a card.
  static String listingShareUrl(String listingId) => '$shareBaseUrl/l/$listingId';

  /// The listing id in a deep link path (`/l/<id>`), or null.
  static String? listingIdFromPath(String? path) {
    final m = RegExp(r'^/l/([A-Za-z0-9_-]{1,128})/?$').firstMatch(path ?? '');
    return m?.group(1);
  }

  /// LAUNCH: set once the iOS app is on the App Store.
  static const String? appStoreUrl = null;

  static const maxListingPhotos = 10;
  static const pageSize = 20;

  /// Upper bound of listings scanned for search and the map. Raise it, or
  /// move search to Algolia/Typesense, as the catalogue grows.
  static const searchScanLimit = 400;
}
