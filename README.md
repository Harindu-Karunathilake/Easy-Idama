<p align="center">
  <img src="assets/wordmark.png" alt="Easy Idama" height="72">
</p>

<p align="center">
  <b>Find, buy and sell land in Sri Lanka.</b><br>
  Verified listings, a map of every plot, and direct chat with sellers.
</p>

<p align="center">
  <a href="https://github.com/Harindu-Karunathilake/Easy-Idama/actions/workflows/ci.yml"><img src="https://github.com/Harindu-Karunathilake/Easy-Idama/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/Harindu-Karunathilake/Easy-Idama/releases/latest"><img src="https://img.shields.io/github/v/release/Harindu-Karunathilake/Easy-Idama?label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter" alt="Flutter 3.50">
  <img src="https://img.shields.io/badge/Firebase-Auth%20%C2%B7%20Firestore%20%C2%B7%20Functions-FFCA28?logo=firebase&logoColor=black" alt="Firebase">
</p>

---

Easy Idama is a land and property marketplace for Sri Lanka. Buyers browse,
search and map listings and chat with sellers. Sellers list land with photos,
a map pin and private ownership documents. An admin team reviews every
listing and can award a paid **Verified** badge after checking the deed.

Built with Flutter (Android first, iOS ready) and Firebase (Auth, Firestore,
Storage, Cloud Functions, Cloud Messaging, App Check). Payments go through
PayHere in LKR.

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/onboarding.jpg" width="200"><br><sub>Welcome</sub></td>
    <td align="center"><img src="docs/screenshots/onboarding-interests.jpg" width="200"><br><sub>Pick your interests</sub></td>
    <td align="center"><img src="docs/screenshots/home.jpg" width="200"><br><sub>Home, picked for you</sub></td>
    <td align="center"><img src="docs/screenshots/listing.jpg" width="200"><br><sub>Listing</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/listing-details.jpg" width="200"><br><sub>Features, map and seller</sub></td>
    <td align="center"><img src="docs/screenshots/search.jpg" width="200"><br><sub>Search</sub></td>
    <td align="center"><img src="docs/screenshots/map.jpg" width="200"><br><sub>Map of listings</sub></td>
    <td align="center"><img src="docs/screenshots/chat.jpg" width="200"><br><sub>Chat and viewing requests</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/sell.jpg" width="200"><br><sub>List your property</sub></td>
    <td align="center"><img src="docs/screenshots/dark-mode.jpg" width="200"><br><sub>Dark mode</sub></td>
    <td></td>
    <td></td>
  </tr>
</table>

<sub>Screenshots use the sample data from <code>tool/seed</code> running on the
Firebase emulators: the people, prices and listings are made up. Photos are
from <a href="https://unsplash.com">Unsplash</a>, credited in
<a href="tool/seed/photos/CREDITS.md">tool/seed/photos/CREDITS.md</a>.</sub>

## Features

**For buyers**

- Browse without an account; sign in with email or a **phone number and SMS
  code** to save, chat or sell
- English, **Sinhala and Tamil** (Settings > Language); menus and the main
  screens are translated, listings stay in the language they were written in
- Onboarding asks what you are here for and which property types and
  districts interest you, then Home shows **Picked for you** (editable any
  time under Settings > Your interests)
- Home feed with featured and latest listings, infinite scroll
- Search by keyword, type, district, price and size (perches/acres/sq ft
  converted automatically), verified-only, four sort orders, recent searches
- **Saved searches with alerts:** tap the bell in Search and get a push as
  soon as a matching listing goes live (Account > Saved searches and alerts)
- **Price-drop alerts** for listings you saved
- Map view (OpenStreetMap) with price pins, "my location" and directions
- Listing page: photo gallery with zoom, price per perch, features, map,
  seller card, share, report, similar listings in the district, plus buyer
  tools:
  - **Price compared with the area:** this listing's price per perch against
    the median of at least 3 similar live listings in the district
  - **Loan repayment estimate** with deposit, interest and term sliders
  - **What's nearby:** distance to the nearest towns, and one-tap map
    searches for schools, hospitals, banks and shops
  - **Before you buy** checklist (deed, survey plan, street line, approvals,
    rates, safe payment) that you can tick off per listing
- **Lawyers and surveyors directory** (lawyers, notaries, surveyors, valuers
  by district), managed by admins
- **Compare** 2 or 3 listings side by side (price, size, price per perch,
  place, features); the cheapest per perch is highlighted
- **Seller profiles:** rating, reviews, typical reply time, join date, agent
  badge and live listings; buyers who chatted with a seller can rate them,
  and anyone can report a seller
- Share any listing: the link (`https://easy-idama-1234.web.app/l/<id>`)
  shows a preview card in WhatsApp, Facebook, X and other apps with the
  cover photo, price, title, type, size, place, verified badge and key
  features, and opens the listing in the app when it is installed
- In-app chat with unread counts, viewing requests, block and report
- Push notifications and an in-app notification inbox

**For sellers**

- Sell flow: up to 10 photos (gallery or camera), map pin, features, phone,
  private deed and survey plan uploads; every new or edited listing goes to
  admin review
- Verified badge: one-time PayHere payment, admins check the documents
- **Boost:** pay through PayHere to feature a live listing at the top of Home
  for 7 or 30 days (prices set by admins); buying again extends it
- **Stats:** views, saves and enquiries on each listing, shown to the seller
- My listings: edit, boost, mark sold, delete, get verified; long-press to
  select several and mark them sold or delete them at once
- **Agent accounts:** turn on "I'm a property agent" in Edit profile to show
  an agency name and Agent badge on your public profile

**For admins**

- Dashboard counts, review queue, verification queue with document viewer,
  reports (with a push to admins for every new report), users (roles,
  suspend, delete), all listings (feature, delete, upgrade first-version
  listings), the lawyers and surveyors directory, and settings for the
  verification fee, boost prices and minimum app version

**Everywhere**

- Account: saved listings, profile photo, settings, change password,
  **delete account**
- Auto-update: Play installs use Google Play in-app updates; APK installs
  check the latest GitHub release and offer the new APK; admins can force an
  update with a minimum build number
- Light and dark themes from one set of design tokens (`AppColors`,
  `AppRadius`, `AppSpacing` in `lib/core/theme.dart`)

## Tech stack

| Layer | Tools |
| --- | --- |
| App | Flutter 3.50, Provider, flutter_map (OpenStreetMap), shared_preferences |
| Backend | Firebase Auth, Cloud Firestore, Cloud Storage, Cloud Functions (Node 22), Cloud Messaging, App Check |
| Payments | PayHere (LKR), confirmed only by the signed server notification |
| CI/CD | GitHub Actions: analyze and test on every push; tagged releases build the APK and AAB |

## Project layout

```
lib/
  config/       app-wide settings (support email, URLs, map tiles, emulators)
  core/         theme and design tokens, formatters, validators, errors, UI helpers
  models/       Listing, ListingFilter, AppUser, chat, notifications,
                saved searches, public profiles and reviews, professionals
  services/     Firestore/Storage/Functions access, payments, updates
  state/        Session (auth + profile), FavoritesStore, PreferencesStore
                (interests, language), CompareStore
  l10n/         English, Sinhala and Tamil strings (.arb) and generated code
  screens/      one folder per area (startup, home, search, listing, sell, chat…)
  widgets/      shared widgets (cards, carousels, badges, empty states…)
functions/      Cloud Functions (payments, boosts, alerts, ratings, stats,
                notifications, moderation, account deletion)
tool/seed/      sample data and photos for the local emulators
tool/rules-check.mjs  checks firestore.rules against the Firestore emulator
firestore.rules, storage.rules, firestore.indexes.json
.github/workflows/  CI and the release build
docs/           launch checklist, privacy policy, terms, screenshots
```

## Getting started

Requirements: Flutter 3.50+, Android Studio (SDK + JDK 17), Node 22, and the
Firebase CLI (`npm i -g firebase-tools`).

```sh
flutter pub get
flutter run
```

That runs against the live Firebase project. To work without touching it,
use the local emulators below.

### Try it with sample data (no Firebase project needed)

The Firebase emulators plus the seed script give you a working app with
12 listings, 4 users (one an agent with a review), a chat, a saved search,
listing stats, a demo lawyers and surveyors directory and notifications, all
on your machine.

```sh
# 1. Start Auth, Firestore and Storage emulators (needs Java 11+)
firebase emulators:start --only auth,firestore,storage

# 2. In a second terminal, load the sample data
cd functions && npm ci && cd ..
node tool/seed/seed.js

# 3. Run the app against the emulators
flutter run --dart-define=USE_EMULATORS=true
```

Sign in as `amaya@example.com` with password `demo-password` (the seed
script creates it in the Auth emulator only). The seed script refuses to run
unless the emulator host variables point at your machine, so it can't write
to a real project. The Android emulator reaches your computer at `10.0.2.2`;
on a real phone pass `--dart-define=EMULATOR_HOST=<your PC's LAN IP>`.

### Tests and checks

```sh
flutter analyze
flutter test
cd functions && npm ci && npm test && cd ..
firebase emulators:exec --only firestore "node tool/rules-check.mjs firestore.rules"
```

The last line runs about 30 allow/deny checks on the security rules (reviews
only after a chat, one view at a time, no self-set boosts, and so on).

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
2. **Auth:** enable Email/Password and **Phone** sign-in. Customise the
   verification and password reset email templates (Authentication >
   Templates). Phone sign-in on Android needs the SHA-1 and SHA-256 from
   step 1 (Play Integrity is used to skip the reCAPTCHA check). For testing,
   add fictional numbers with fixed codes under Authentication > Sign-in
   method > Phone > Phone numbers for testing. SMS is billed per message
   after the free tier; set an SMS region policy that allows only Sri Lanka
   (+94) to block abuse.
3. **Firestore location** must match the functions region. Functions run in
   `asia-south1` (Mumbai); change `FUNCTIONS_REGION` in `functions/.env` and
   `AppConfig.functionsRegion` together if your Firestore is elsewhere.
4. **Deploy rules, indexes and functions** (the new indexes, including the
   collection-group ones for saved searches, favourites and reviews, take a
   few minutes to build before alerts work):
   ```sh
   firebase login
   firebase functions:secrets:set PAYHERE_APP_SECRET
   firebase deploy --only firestore,storage,functions,hosting
   ```
5. **First admin:** sign up in the app, then in the Firestore console set
   `Users/<your uid>.role` to `admin`. After that, admins manage roles from
   the app.
6. **First-version data:** open Admin > All listings and tap the upgrade
   button to give old listings the new fields. They land in the review queue.
7. **App Check:** register Play Integrity for the Android app, watch the
   metrics for a week, then enforce it for Firestore, Storage and Functions.

## Share links

Sharing a listing sends `https://easy-idama-1234.web.app/l/<listingId>`.
Firebase Hosting passes `/l/**` to the `listingPage` function, which returns
a small page with Open Graph and Twitter Card tags (cover photo as the image,
"price · title" as the headline, and type, size, place, verified status and
features as the description). Social apps read those tags to draw the card.
Only approved and sold listings are shown; pending, rejected and missing ones
get a neutral "not available" page. The HTML is built in
`functions/src/share.js`.

- Deploy it with `firebase deploy --only hosting,functions`.
- To use your own domain, connect it in Hosting, then change
  `AppConfig.shareBaseUrl`, the `SHARE_BASE_URL` parameter in
  `functions/.env` and the App Links host in `AndroidManifest.xml`.
- **Open links in the app (Android App Links):** create
  `hosting/.well-known/assetlinks.json` with your release key's SHA-256
  (Play Console > App integrity, or `keytool -list -v -keystore upload-keystore.jks`):
  ```json
  [{"relation":["delegate_permission/common.handle_all_urls"],
    "target":{"namespace":"android_app","package_name":"lk.easyidama.app",
              "sha256_cert_fingerprints":["AA:BB:…"]}}]
  ```
  Until then, links open the web page, whose **Open in Easy Idama** button
  uses the `easyidama://app/l/<id>` scheme.
- Check a card with Facebook's Sharing Debugger or by pasting a link in
  WhatsApp. Apps cache previews, so re-scrape after changing a listing.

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
6. Change the verification fee and the boost prices any time from Admin >
   App settings. Boost prices are stored in `config/public.boostPlans` as
   `{"7": 1500, "30": 4500}` (days: rupees). The server always charges its
   own price, and the hourly `expireBoosts` function un-features listings
   when the boost ends (it needs Cloud Scheduler, included in Blaze).

## How the growth features work

| Feature | Where the data lives | Who writes it |
| --- | --- | --- |
| Saved searches | `Users/{uid}/savedSearches` | The user; `onListingUpdated` matches each newly live listing against searches with alerts on (`functions/src/growth.js` `matchesSearch`) and sends one push per user |
| Price-drop alerts | `Users/{uid}/favorites` (`listingId`) | `onListingUpdated` notifies everyone who saved the listing when the price goes down |
| Seller profiles | `PublicProfiles/{uid}` | `onUserWritten` copies the public parts of `Users/{uid}`; `onChatMessageCreated` adds reply times |
| Ratings | `PublicProfiles/{uid}/reviews/{reviewerUid}` | The reviewer, only after a chat with the seller; `onReviewWritten` updates the average |
| Listing stats | `listingStats/{listingId}` | The app adds one view at a time; `onFavoriteWritten` counts saves; the first message per buyer counts as an enquiry |
| Boosts | `Listings/{id}.featured`, `boostedUntil` | `payhereNotify` after a paid `listing_boost`; `expireBoosts` ends them |
| Directory | `professionals/{id}` | Admins (Admin > Lawyers and surveyors); buyers see active entries |
| Language | On the device | Settings > Language. Strings live in `lib/l10n/app_*.arb`; the Sinhala and Tamil text needs a native speaker's review before launch |

Push notification text from Cloud Functions is still English only.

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
