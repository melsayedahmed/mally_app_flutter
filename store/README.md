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
flutter build appbundle --release --dart-define-from-file=firebase.json   # → build/app/outputs/bundle/release/app-release.aab (upload this)
flutter build apk --release --dart-define-from-file=firebase.json         # → a signed APK to install directly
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
