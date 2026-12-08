# mally

A new Flutter project.

## Android: two builds

The same app (id `app.mali.mally`, the same signing key) in two flavors, so every Android command names one:

- `direct` — the APK installed from the releases page (`mally.apk`). It may read bank SMS («رسائل البنك»), off
  until the user turns it on; `android/app/src/direct/AndroidManifest.xml` is the only place `READ_SMS` is declared.
- `play` — the Google Play bundle (`mally.aab`). It never asks for any SMS permission (Play allows it to default
  SMS apps only), and the app hides «رسائل البنك» there.

`flutter run --flavor direct`, `flutter build apk --flavor direct`, `flutter build appbundle --flavor play`. The
release workflow checks that only the direct APK holds `READ_SMS`. iPhone never reads SMS.

## iPhone (TestFlight)

The iPhone app (`ios/`, bundle id `app.mali.mally`) is built only when started by hand: Actions → **iOS release**
→ Run workflow (`.github/workflows/ios-release.yml`, macOS). Pushes to main build Android only. Until the Apple
secrets exist, a run only checks that the iPhone app builds. Every run also leaves `mally-unsigned.ipa` as an
Artifact, to sign and install from Windows with Sideloadly and a free Apple ID: `store/README-ios-sideload.md`.

TestFlight, one-time setup:

1. Apple Developer Program for the account, then in App Store Connect: My Apps → + → New App,
   bundle id `app.mali.mally`. In its TestFlight tab: Test Information (description, feedback email,
   review contact), then External Testing → + a group named `Public` → enable its Public Link.
2. Users and Access → Integrations → App Store Connect API → a key with the **Admin** role
   (automatic signing creates the distribution certificate and profile itself).
3. Repository secrets: `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_BASE64` (base64 of the .p8).
4. Firebase: add an iOS app (`app.mali.mally`) to the project, upload an APNs key (developer.apple.com →
   Keys → Apple Push Notifications service) under Project settings → Cloud Messaging, and add
   `FIREBASE_IOS_APP_ID` (GOOGLE_APP_ID) and `FIREBASE_IOS_API_KEY` (API_KEY) from its
   GoogleService-Info.plist to `firebase.json` and the `FIREBASE_DEFINES_JSON` secret.

Each upload is given to the `Public` group (`testflight` job, `.github/scripts/testflight.py`) and its public
link is written on the run page and under the APK in the Android release of the same commit. Apple reviews the first build of
each version (usually within a day) before the link installs it; TestFlight builds expire after 90 days.
