# EasyIdama

A Sri Lankan land and property marketplace. Buyers browse, search and map
listings and chat with sellers; sellers list land with photos, a map pin and
private ownership documents; an admin team reviews every listing and can award
a paid **Verified** badge after checking the deed.

Built with Flutter (Android first, iOS ready) and Firebase (Auth, Firestore,
Storage, Cloud Functions, Cloud Messaging, App Check). Payments go through
PayHere in LKR.

## Features

- Browse without an account; sign in to save, chat or sell
- Home feed with featured and latest listings, infinite scroll
- Search by keyword, type, district, price and size (perches/acres/sq ft
  converted automatically), verified-only, four sort orders, recent searches
- Map view (OpenStreetMap) with price pins, "my location" and directions
- Listing page: photo gallery with zoom, price per perch, features, map,
  seller card, safety tips, share, report, similar listings in the district
- Sell flow: up to 10 photos (gallery or camera), map pin, features, phone,
  private deed and survey plan uploads; every new or edited listing goes to
  admin review
- Verified badge: one-time PayHere payment, admins check the documents
- In-app chat with unread counts, viewing requests, block and report
- Push notifications and an in-app notification inbox
- Account: my listings (edit, mark sold, delete, get verified), saved
  listings, profile photo, settings, change password, **delete account**
- Admin: dashboard counts, review queue, verification queue with document
  viewer, reports, users (roles, suspend, delete), all listings (feature,
  delete, upgrade first-version listings), fee and minimum-version settings
- Auto-update: Play installs use Google Play in-app updates; APK installs
  check the latest GitHub release and offer the new APK; admins can force
  an update with a minimum build number
- Light and dark themes

## Project layout

```
lib/
  config/       app-wide settings (support email, URLs, map tiles…)
  core/         theme, formatters, validators, error messages, UI helpers
  models/       Listing, ListingFilter, AppUser, chat, notifications
  services/     Firestore/Storage/Functions access, payments, updates
  state/        Session (auth + profile) and FavoritesStore
  screens/      one folder per area (home, search, listing, sell, chat…)
  widgets/      shared widgets (cards, badges, empty states…)
functions/      Cloud Functions (payments, notifications, moderation, account deletion)
firestore.rules, storage.rules, firestore.indexes.json
.github/workflows/  CI and the release build
docs/           launch checklist, privacy policy, terms
```

## Running locally

Requirements: Flutter 3.50+, Android Studio (SDK + JDK 17), Node 22 for
functions, the Firebase CLI (`npm i -g firebase-tools`).

```sh
flutter pub get
flutter run
```

Tests and checks:

```sh
flutter analyze
flutter test
cd functions && npm ci && npm test
```

## Firebase setup

The app uses project `easy-idama-1234` (see `.firebaserc`). It needs the
**Blaze** plan for Cloud Functions.

1. **Register the Android app.** Firebase console > Project settings > Add
   app > Android, package `lk.easyidama.app`. Add the SHA-1 and SHA-256 of
   your upload key (and of the Play app signing key later). Then regenerate
   `lib/firebase_options.dart`:
   ```sh
   dart pub global activate flutterfire_cli
   flutterfire configure --project=easy-idama-1234 --platforms=android,ios
   ```
2. **Auth:** enable Email/Password sign-in. Customise the verification and
   password reset email templates (Authentication > Templates).
3. **Firestore location** must match the functions region. Functions run in
   `asia-south1` (Mumbai); change `FUNCTIONS_REGION` in `functions/.env` and
   `AppConfig.functionsRegion` together if your Firestore is elsewhere.
4. **Deploy rules, indexes and functions:**
   ```sh
   firebase login
   firebase functions:secrets:set PAYHERE_APP_SECRET
   firebase deploy --only firestore,storage,functions
   ```
5. **First admin:** sign up in the app, then in the Firestore console set
   `Users/<your uid>.role` to `admin`. After that, admins manage roles from
   the app.
6. **First-version data:** open Admin > All listings and tap the upgrade
   button to give old listings the new fields. They land in the review queue.
7. **App Check:** register Play Integrity for the Android app, watch the
   metrics for a week, then enforce it for Firestore, Storage and Functions.

## PayHere

1. Create a merchant account at payhere.lk (use the sandbox first).
2. Settings > Domains & Credentials > **Add App**, package
   `lk.easyidama.app`. Note the merchant ID and the app's secret.
3. Put the merchant ID in `functions/.env` (`PAYHERE_MERCHANT_ID`) and the
   secret in Secret Manager: `firebase functions:secrets:set PAYHERE_APP_SECRET`.
4. Set `PAYHERE_SANDBOX=false` in `functions/.env` when going live.
5. The notify URL is the `payhereNotify` function's URL, sent with each
   payment automatically. Only that signed server notification marks a
   payment as paid.
6. Change the fee any time from Admin > App settings.

## Releases and auto-update

Releases are built by `.github/workflows/release.yml`.

One-time setup:

1. Create an upload keystore and keep it safe (losing it means you can't
   update the app):
   ```sh
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Add repository secrets (Settings > Secrets and variables > Actions):
   `ANDROID_KEYSTORE_BASE64` (output of `base64 -w0 upload-keystore.jks`),
   `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
3. The update check reads the GitHub API without a token, so the repository
   (or at least its releases) must be public. If the repo stays private,
   distribute through Google Play only.

Each release:

1. Draft a new release on GitHub with a tag like `v1.2.0` and notes (the
   notes are shown in the app's update dialog), then **Publish**.
2. The workflow tests, builds and attaches `easy-idama-v1.2.0.apk` and
   `.aab`. The version code comes from the tag (`1.2.0` → `10200`).
3. Upload the `.aab` to Google Play.
4. Installed apps pick it up on next launch (checked at most every 6 hours,
   or from Settings > Check for updates). Play installs update through
   Google Play; APK installs download the new APK.
5. To force everyone off a broken version, set Admin > App settings >
   Minimum supported build to the new version code.

Local release build (needs `android/key.properties`, see
`android/app/build.gradle.kts`):

```sh
flutter build appbundle --release
```

Before launch, work through [docs/LAUNCH_CHECKLIST.md](docs/LAUNCH_CHECKLIST.md).
