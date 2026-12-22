# Firebase and AdMob setup

Phase 1 scaffolding compiles and runs without a Firebase project. `FirebaseBootstrap.init()` returns `configured: false` when this stub has no options, and `AdsComposition.create` keeps `StaticAdsRemoteConfig`, `FakeAdsGateway`, and `FakeBannerAdsPort`. Nothing here throws on launch.

Real Auth, Remote Config, Crashlytics, Analytics, and AdMob turn on only after the files and ids below exist **and** Firebase actually starts. Debug builds may fill Google's **sample** ad unit ids; release builds do not.

Drive backup uses `FirebaseGoogleBackupAuth` when Firebase starts, and falls back to `GoogleBackupAuth` otherwise. Client ids still come from `google_config.json` / dart-defines.

## Active project (palvaibhav89@gmail.com)

| | |
|---|---|
| **Project ID** | `tankful-app-pal` |
| **Display name** | Tankful |
| **Android package** | `com.techknights.tankful` |
| **iOS bundle** | `com.techknights.tankful` |
| **SHA-1 (dev keystore)** | already registered |

Old Google OAuth client ids (`633354503777-…`) were **removed** from `google_config.json` and `Info.plist`. Do not reuse them.

## 1. Google Auth (done for tankful-app-pal)

Google provider is enabled. Client ids come from the downloaded SDK configs — do
**not** hand-edit `google-services.json` / `GoogleService-Info.plist`.

Refresh the native files:

```sh
firebase apps:sdkconfig ANDROID 1:267139862635:android:d782f04416867f5585212e \
  --project tankful-app-pal -o android/app/google-services.json
firebase apps:sdkconfig IOS 1:267139862635:ios:75e068b2b5398f3885212e \
  --project tankful-app-pal -o ios/Runner/GoogleService-Info.plist
```

(Remove the target file first if the CLI refuses to overwrite.)

## 2. Google sign-in (Auth) client ids

From the downloaded configs (also written into `google_config.json`):

1. Web client ID (`client_type` 3) → `TANKFUL_GOOGLE_WEB_CLIENT_ID` (Android `serverClientId`).
2. iOS client ID → `TANKFUL_GOOGLE_IOS_CLIENT_ID` and its `REVERSED_CLIENT_ID` URL scheme in `ios/Runner/Info.plist`.

Current values (tankful-app-pal):

* Web: `267139862635-n2isbvukebqg342avf2jp6jndej4uatr.apps.googleusercontent.com`
* iOS: `267139862635-h57s1k27lsvk6fpo4pudls8r3917e4qj.apps.googleusercontent.com`
* Reversed: `com.googleusercontent.apps.267139862635-h57s1k27lsvk6fpo4pudls8r3917e4qj`

## 3. Where the client files go

| File | Path | Git |
|---|---|---|
| Android google-services | `android/app/google-services.json` | gitignored |
| iOS plist | `ios/Runner/GoogleService-Info.plist` | gitignored |
| Dart options | `lib/firebase_options.dart` | stub is committed |

Generate Dart options (overwrites the stub):

```sh
dart pub global activate flutterfire_cli
flutterfire configure
```

The generated `DefaultFirebaseOptions` must still expose:

```dart
static bool get isConfigured => true;
```

`FirebaseBootstrap` uses `tryFromEnvironment()` first, then `isConfigured` / `currentPlatform`. If `flutterfire configure` removes `tryFromEnvironment`, either paste that method back from the stub or rely on `isConfigured => true`.

Do **not** commit `google-services.json` or `GoogleService-Info.plist`. After the Android file exists, apply the Google services plugin in `android/settings.gradle.kts` and `android/app/build.gradle.kts` (FlutterFire's Android steps). Leave the plugin off until the json is present — applying it without the file fails the Android build.

### Dart-defines for Firebase client API keys

GitHub secret scanning flags Firebase **client** API keys in git. They are not
server secrets (they ship inside every app binary and are restricted by package
/ bundle), but we still keep them out of the repo.

Copy `firebase_config.example.json` → `firebase_config.json` (gitignored) and
fill the keys from the downloaded `google-services.json` /
`GoogleService-Info.plist`.

| Define | Required |
|---|---|
| `TANKFUL_FIREBASE_API_KEY_ANDROID` | yes (device Android) |
| `TANKFUL_FIREBASE_API_KEY_IOS` | yes (device iOS) |
| `TANKFUL_FIREBASE_API_KEY` | optional fallback for either platform |
| `TANKFUL_FIREBASE_APP_ID` + `TANKFUL_FIREBASE_MESSAGING_SENDER_ID` + `TANKFUL_FIREBASE_PROJECT_ID` | only for full `tryFromEnvironment()` override |

```sh
flutter run \
  --dart-define-from-file=firebase_config.json \
  --dart-define-from-file=google_config.json \
  --dart-define-from-file=ads_config.json
```

If GitHub already alerted on an old commit, remove the keys from `HEAD` (done),
**rotate** the keys in Google Cloud → APIs & Credentials if the repo is public,
then dismiss/resolve the alert.

## 4. Remote Config keys

Create these parameters in Firebase → **Remote Config**. Types and defaults match `AdsPolicy.defaults`. `FirebaseAdsRemoteConfig` calls `setDefaults` with the same map, then `fetchAndActivate`. `watch()` listens to `onConfigUpdated`.

| Key | Type | Default | Notes |
|---|---|---|---|
| `ads_enabled` | bool | `true` | `false` is the kill switch: unlimited logging, banners hidden |
| `banner_enabled` | bool | `true` | Dashboard and History |
| `n_free` | number | `3` | First-run grant only |
| `n_per_reward` | number | `3` | Added after a successful rewarded watch |
| `reward_timeout_ms` | number | `15000` | Passed to the gateway as a `Duration` |

Changing `n_free` after an install does not re-seed a quota that is already initialized.

## 5. AdMob

1. In AdMob, create an app for Android and one for iOS, and link them to this Firebase project.
2. Create a **rewarded** unit and a **banner** unit for each platform.
3. Pass the unit ids with `--dart-define` (or `--dart-define-from-file`). Empty values mean AdMob is not configured. Release builds do not invent ids.

| Define | Slot |
|---|---|
| `TANKFUL_ADMOB_APP_ID_ANDROID` | Android app id |
| `TANKFUL_ADMOB_APP_ID_IOS` | iOS app id |
| `TANKFUL_ADMOB_REWARDED_ANDROID` | Android rewarded unit |
| `TANKFUL_ADMOB_REWARDED_IOS` | iOS rewarded unit |
| `TANKFUL_ADMOB_BANNER_ANDROID` | Android banner unit |
| `TANKFUL_ADMOB_BANNER_IOS` | iOS banner unit |

`AdMobAdsGateway.isConfigured` is true when the **app id and rewarded unit** for the current platform are non-empty. A missing banner unit leaves rewarded ads on and the banner slot collapsed.

Debug composition (`kDebugMode`, not web) may fill Google's published **sample** ids when those defines are empty. That still does nothing until Firebase has started — both are required before `useRealAds` sticks. Sample ids are for AdMob's own test ads. Do not ship them.

| Slot | Android sample | iOS sample |
|---|---|---|
| App ID | `ca-app-pub-3940256099942544~3347511713` | `ca-app-pub-3940256099942544~1458002511` |
| Rewarded | `ca-app-pub-3940256099942544/5224354917` | `ca-app-pub-3940256099942544/1712485313` |
| Banner | `ca-app-pub-3940256099942544/6300978111` | `ca-app-pub-3940256099942544/2934735716` |

### App id the native SDK reads at process start

The Mobile Ads SDK crashes the process if the app id is missing, even when Dart stays on the fake gateway. The repo therefore defaults to Google's **sample** app id so unconfigured builds still launch. Replace it before a store build.

Android — `android/app/build.gradle.kts` sets manifest placeholder `adMobAppId`. Override:

```sh
flutter build appbundle --release -PTANKFUL_ADMOB_APP_ID=ca-app-pub-xxxxxxxxxxxxxxxx~yyyyyyyyyy
```

The manifest entry is `com.google.android.gms.ads.APPLICATION_ID` → `${adMobAppId}`.

iOS — `ios/Runner/Info.plist` key `GADApplicationIdentifier` is the real iOS AdMob app id. It must match `TANKFUL_ADMOB_APP_ID_IOS`.

`SKAdNetworkItems` in the same plist lists Google and the partner buyer IDs from https://developers.google.com/admob/ios/3p-skadnetworks. iOS uses those IDs to attribute ad-driven installs when the advertising identifier is unavailable. Refresh the list when Google updates that page. Test ads can still show without these entries.

The Dart app id and the manifest / plist app id are separate. A real unit id with the sample app id still in the manifest will not fill.

## 6. What comes on by itself

`main.dart` calls `FirebaseBootstrap.init()` before `AdsComposition.create`.

- Firebase options missing → bootstrap `configured: false`.
- `useRealAds` is passed only when bootstrap succeeded **and** AdMob ids are present (debug samples count).
- `AdsComposition` still checks both. If either is missing it builds the fake / static graph and does not throw.
- Crashlytics and Analytics collection is enabled after Firebase actually starts, including debug builds. No fill-up, odometer, notes, or email go into event params (Task 5 adds the event wrapper).

## 7. Manual device QA

- Settings → Backup: Google sign-in (Firebase Auth) + Drive sync + sign-out.
- Soft-lock: rewarded gate when quota empty; banners on Dashboard/History.
- Remote Config kill switch `ads_enabled=false`.
- Crashlytics test crash; Analytics events in DebugView. Debug builds collect both. For Analytics DebugView on Android, run `adb shell setprop debug.firebase.analytics.app com.techknights.tankful` before launching the app.
- iOS App Tracking Transparency for personalized ads (test ads work without it). `SKAdNetworkItems` is already in `ios/Runner/Info.plist`.

Build with Firebase API keys + Google client ids + AdMob unit ids:

```sh
flutter run \
  --dart-define-from-file=firebase_config.json \
  --dart-define-from-file=google_config.json \
  --dart-define-from-file=ads_config.json
```

Tankful AdMob ids (also in `ads_config.json`):

| Slot | ID |
|---|---|
| Android app | `ca-app-pub-5532620577740338~4326135962` |
| Android rewarded | `ca-app-pub-5532620577740338/7702099187` |
| Android banner | `ca-app-pub-5532620577740338/3802382624` |
| iOS app | `ca-app-pub-5532620577740338~3024487577` |
| iOS rewarded | `ca-app-pub-5532620577740338/2776929779` |
| iOS banner | `ca-app-pub-5532620577740338/9150766437` |

**Debug builds** always use Google's sample ad units (even if `ads_config.json` is present) so dogfooding cannot create invalid traffic. Release/profile use the real ids. Optional hashed test devices: `--dart-define=TANKFUL_ADMOB_TEST_DEVICE_IDS=…` (from AdMob → Settings → Test devices, or the SDK log line).

### Link AdMob ↔ Firebase (console only — no API)

For **each** Tankful app in [AdMob Apps](https://admob.google.com/v2/apps):

1. Open the app → **App settings** (gear)
2. Turn on **User metrics** → Save
3. **Firebase integration** / **Link to Firebase** → project **`tankful-app-pal`**
4. Pick the matching Firebase app (`com.techknights.tankful` Android or iOS) → Link

Docs: https://support.google.com/admob/answer/6383165
