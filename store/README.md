# Google Play release kit — Mally 1.0.0

## What is here

| Path | Play Console field |
|---|---|
| `listing/ar/`, `listing/en/` — `title.txt` (≤30), `short-description.txt` (≤80), `full-description.txt` (≤4000) | Main store listing (Arabic default, English translation) |
| `graphics/icon-512.png` (512×512, 32-bit PNG) | App icon |
| `graphics/feature-graphic-ar.png`, `-en.png` (1024×500, 24-bit PNG) | Feature graphic |
| `graphics/screenshots/ar/`, `/en/` (6 × 1080×1920, 24-bit PNG) | Phone screenshots |
| `data-safety.md` | Data safety form, app content declarations, privacy and deletion links |

The screenshots show the app's invented demo data and say so on every image («بيانات توضيحية» / "Sample data").

## Regenerating the graphics

```sh
flutter test store/tool/store_art_test.dart
# Play wants 24-bit PNG (no alpha) for screenshots and the feature graphic:
python -c "from PIL import Image; import glob; [Image.open(f).convert('RGB').save(f) for f in glob.glob('store/graphics/**/*.png', recursive=True) if not f.endswith('icon-512.png')]"
```

## The user guide's screenshots (assets/guide)

The guide (More → دليل الاستخدام) shows each topic on this app's own screens, in dark mode, on the web guide's invented
demo accounts (never real data):

1. From the main repo: `npx tsx "<app>/store/tool/guide_stack.mts" <data.json> <stop-file>` — the web guide
   capture's throwaway stack (its own temporary database, no keys) seeded with the demo accounts; it prints `READY`
   and runs until `<stop-file>` exists.
2. `GUIDE_DATA=<data.json> GUIDE_OUT=<dir> flutter test store/tool/guide_shots_test.dart` (`GUIDE_ONLY=id,id` for a
   few topics). It saves `<dir>/{ar,en}/<topic>.png` and `report.txt`.
3. Convert to JPEG (780×1688, quality 82) into `assets/guide/{ar,en}/<topic>.jpg`, and the same files into the
   main repo's `apps/web/public/guide/shots/{ar,en}/mobile/<topic>.jpg` (the website's guide and landing page show
   these phone pictures too), updating each one's `bytes` in `apps/web/src/features/guide/screenshots.json`.

Every topic has its screen in the app (the last web-only pages are in `lib/features/extras`), so every phone picture
in the app's guide and on the website comes from the app.

## The website's landing page

- Its hero phone shows this app's home screen on the demo data:
  `flutter test store/tool/store_art_test.dart --name=website.phone` → `store/graphics/web/{ar,en}-home.png`, saved as
  WebP to the main repo's `apps/web/public/landing/app/{ar,en}-phone.webp`.
- Its «تطبيق مالي للموبايل» section uses three of the Play screenshots (`01-home`, `04-cards`, `06-dark`), resized to
  540×960 WebP as `apps/web/public/landing/app/{ar,en}-{home,cards,dark}.webp`.

## Automatic releases (GitHub Actions)

Every push to `main` runs `.github/workflows/android-release.yml`: `flutter analyze`, the tests, then a signed
build published as a GitHub Release (`vNAME-CODE`) with `mally.apk` (install directly) and `mally.aab` (Play).
Pushes that only touch `store/` or `*.md` don't build; **Actions → Android release → Run workflow** builds by hand.

- Version name: `version:` in `pubspec.yaml`. Version code: the workflow's run number (always growing).
- The workflow checks the APK's and the bundle's certificate against the upload key's SHA-256 below.
- Secrets (repo Settings → Secrets → Actions): `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_PASSWORD`, `FIREBASE_DEFINES_JSON`. Replace them there if the key or Firebase project changes.
- Latest APK (needs access to this private repo):
  https://github.com/melsayedahmed/mally_app_flutter/releases/latest/download/mally.apk

## Building the release on this laptop

```sh
flutter build appbundle --flavor play --release --dart-define-from-file=firebase.json   # → build/app/outputs/bundle/playRelease/app-play-release.aab (upload this; no SMS permission)
flutter build apk --flavor direct --release --dart-define-from-file=firebase.json   # → build/app/outputs/flutter-apk/app-direct-release.apk, to install directly (may read bank SMS when turned on)
```

- A release build talks to **https://mally-finance.com** (override with `--dart-define=MALLY_API=…`). It refuses
  plain HTTP.
- `firebase.json` (from `android/app/google-services.json`) is git-ignored; without it notifications are off.
- The message "Release app bundle failed to strip debug symbols" is a false alarm here: `apkanalyzer.bat` breaks
  on the space in `D:\mally application`. The bundle does carry the symbols under
  `BUNDLE-METADATA/com.android.tools.build.debugsymbols` and stripped libraries.
- Bump `version:` in `pubspec.yaml` (`1.0.0+1` → `1.0.1+2` …) before every upload; Play refuses a repeated code.

## The upload key — back it up

- Keystore: `D:\mally application\keys\mally-upload.jks` (alias `mally-upload`, RSA 4096, valid 10,000 days).
- Passwords: `android/key.properties` (git-ignored) and a copy in `D:\mally application\keys\key.properties.backup`.
- SHA-256: `D0:40:E4:77:7D:3B:9A:23:D0:A5:F7:E6:31:F6:F0:5A:54:CA:7C:9E:CD:52:12:76:69:5C:72:D7:B3:F8:00:7B`
- Keep a copy of the `keys` folder off this laptop (encrypted USB / password manager). With **Play App Signing**
  (the default for new apps) Google holds the app-signing key and this is the *upload* key: if it is lost it can be
  reset through Play support, but that takes days.

## Before the first upload

- Production must serve migration 0130 and have `FCM_SERVICE_ACCOUNT_BASE64` set, or the app's notifications stay
  off (everything else works).
- Deploy the updated privacy policy (packages/shared/src/legal/privacy-policy.ts) so
  https://mally-finance.com/privacy describes the Android app before the listing goes live.
- Create the reviewer account named in `data-safety.md` (App access).
