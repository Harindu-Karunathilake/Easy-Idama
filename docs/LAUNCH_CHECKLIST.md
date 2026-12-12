# Launch checklist

Things only the team can do (accounts, keys, legal). Tick them off before
publishing to Google Play.

## Firebase

- [ ] Project on the Blaze plan, with a budget alert set
- [ ] Android app `lk.easyidama.app` registered, SHA-1/SHA-256 added for the
      upload key and the Play app-signing key
- [ ] `flutterfire configure` re-run, new `lib/firebase_options.dart` committed
- [ ] Email/Password sign-in enabled, email templates branded
- [ ] Phone sign-in enabled; SMS region policy allows only Sri Lanka (+94);
      test numbers added for reviewers; SMS cost included in the budget alert
- [ ] `firebase deploy --only firestore,storage,functions` done, and the new
      indexes (Firestore > Indexes) show as enabled, not building
- [ ] Cloud Scheduler API enabled (the hourly `expireBoosts` and nightly
      `refreshTrends` jobs need it)
- [ ] Hosting deployed (`firebase deploy --only hosting`) so `/browse` and
      `/sitemap.xml` reach the functions; sitemap submitted in Google Search
      Console
- [ ] Crashlytics and Analytics turned on in the Firebase console; Analytics
      data retention set; first crash from a release build shows up
- [ ] A few landmarks added (Admin > Map landmarks) for the main districts
- [ ] Sinhala and Tamil push texts in `functions/src/i18n.js` reviewed by a
      native speaker, along with `lib/l10n/app_si.arb` and `app_ta.arb`
- [ ] Functions region matches the Firestore location
- [ ] First admin account set (`Users/<uid>.role = "admin"`)
- [ ] Old listings upgraded from Admin > All listings, then reviewed
- [ ] App Check: Play Integrity registered; enforcement on after checking metrics
- [ ] The old Android app (`com.example.mad`) and its API key restrictions
      cleaned up in the Firebase/Google Cloud console

## Payments (PayHere)

- [ ] Live merchant account approved
- [ ] App added for `lk.easyidama.app`; merchant ID in `functions/.env`
- [ ] `PAYHERE_APP_SECRET` set with `firebase functions:secrets:set`
- [ ] Sandbox test payment completed end to end (badge goes to "in review")
- [ ] `PAYHERE_SANDBOX=false` and functions redeployed
- [ ] Refund process agreed for rejected verifications
- [ ] Boost prices agreed and set in Admin > App settings; sandbox boost paid
      end to end (listing shows in Featured, ends after the boost period)
- [ ] Refund policy for boosts written down (for example, listing removed by
      moderators during a boost)
- [ ] Credit pack prices and the document check fee agreed and set in Admin >
      App settings; sandbox purchase of each completed end to end
- [ ] Lawyers agreed to take document checks, with a turnaround time and fee
      split; refund policy for checks that can't be done

## Releases

- [ ] Upload keystore created and backed up in two safe places
- [ ] GitHub secrets added (see README > Releases)
- [ ] Repository releases public (needed for APK auto-update), or Play-only
- [ ] First release `v1.0.0` published and the workflow attached the APK/AAB

## Google Play

- [ ] Developer account (organisation account recommended)
- [ ] Play App Signing enabled
- [ ] Store listing: icon, feature graphic, 4+ screenshots, short and full description
- [ ] Privacy policy URL (host `docs/privacy-policy.md`, e.g. GitHub Pages)
- [ ] Data safety form: email, name, phone (optional, or used to sign in),
      photos, approximate and precise location (optional, map pin), messages,
      reviews, app interactions (listing views), device tokens;
      encrypted in transit; users can delete their account in the app
- [ ] Account deletion URL (Play requires a web link too: a page explaining
      Settings > Delete account, or an email address)
- [ ] Content rating questionnaire (user-generated content, users can
      interact, no gambling)
- [ ] Target audience 18+
- [ ] Internal testing track first, then closed testing with 12+ testers for
      14 days if the developer account is personal (Play requirement)

## Content and support

- [ ] Sinhala and Tamil strings (`lib/l10n/app_si.arb`, `app_ta.arb`)
      reviewed by native speakers
- [ ] Lawyers and surveyors directory filled with real, consenting
      professionals (the seed entries are made up and only exist in the
      emulator); agree whether listings are free or paid
- [ ] Moderation plan for reviews and reported sellers (who checks, how fast)

- [ ] `AppConfig.supportEmail` points at a real, monitored inbox
- [ ] Privacy policy and terms reviewed by someone with legal knowledge in Sri Lanka
- [ ] Review team knows the review and verification guidelines and response times
- [ ] OpenStreetMap tile usage: fine for a small launch; switch
      `AppConfig.mapTileUrl` to a paid provider (MapTiler, Stadia, Mapbox)
      before heavy traffic, per the OSM tile usage policy

## Smoke test on a real phone (release build)

- [ ] Sign up, confirm email, sign out, sign in, reset password
- [ ] Sign in with a phone number (real SIM and a test number); delete that
      account (it asks to type DELETE, not a password)
- [ ] Switch the language to Sinhala and Tamil; check Home, Account,
      Settings and a listing page read well and nothing overflows
- [ ] Create a listing with photos, pin and deed; edit it
- [ ] Approve it as admin; it appears on Home, Search and the map
- [ ] Chat between two accounts; push notification arrives; block works
- [ ] Request a viewing; mark as sold; delete
- [ ] Pay for verification (sandbox) and grant the badge
- [ ] Save a search with alerts, publish a matching listing, get the push
- [ ] Lower the price of a saved listing; the price-drop push arrives
- [ ] Chat with a seller, then rate them; the rating shows on their profile
- [ ] Compare three listings; boost a listing (sandbox) and see it in Featured
- [ ] Views, saves and enquiries go up on the seller's listing
- [ ] Delete account; listings and files are gone
- [ ] Update dialog appears after publishing a newer release
