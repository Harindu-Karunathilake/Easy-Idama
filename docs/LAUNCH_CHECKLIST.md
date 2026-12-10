# Launch checklist

Things only the team can do (accounts, keys, legal). Tick them off before
publishing to Google Play.

## Firebase

- [ ] Project on the Blaze plan, with a budget alert set
- [ ] Android app `lk.easyidama.app` registered, SHA-1/SHA-256 added for the
      upload key and the Play app-signing key
- [ ] `flutterfire configure` re-run, new `lib/firebase_options.dart` committed
- [ ] Email/Password sign-in enabled, email templates branded
- [ ] `firebase deploy --only firestore,storage,functions` done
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
- [ ] Data safety form: email, name, phone (optional), photos, approximate
      and precise location (optional, map pin), messages, device tokens;
      encrypted in transit; users can delete their account in the app
- [ ] Account deletion URL (Play requires a web link too: a page explaining
      Settings > Delete account, or an email address)
- [ ] Content rating questionnaire (user-generated content, users can
      interact, no gambling)
- [ ] Target audience 18+
- [ ] Internal testing track first, then closed testing with 12+ testers for
      14 days if the developer account is personal (Play requirement)

## Content and support

- [ ] `AppConfig.supportEmail` points at a real, monitored inbox
- [ ] Privacy policy and terms reviewed by someone with legal knowledge in Sri Lanka
- [ ] Review team knows the review and verification guidelines and response times
- [ ] OpenStreetMap tile usage: fine for a small launch; switch
      `AppConfig.mapTileUrl` to a paid provider (MapTiler, Stadia, Mapbox)
      before heavy traffic, per the OSM tile usage policy

## Smoke test on a real phone (release build)

- [ ] Sign up, confirm email, sign out, sign in, reset password
- [ ] Create a listing with photos, pin and deed; edit it
- [ ] Approve it as admin; it appears on Home, Search and the map
- [ ] Chat between two accounts; push notification arrives; block works
- [ ] Request a viewing; mark as sold; delete
- [ ] Pay for verification (sandbox) and grant the badge
- [ ] Delete account; listings and files are gone
- [ ] Update dialog appears after publishing a newer release
