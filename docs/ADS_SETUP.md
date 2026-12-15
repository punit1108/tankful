# Ads setup

Rewarded unlocks and banners use fakes until Firebase and AdMob are both configured. The console steps, file paths, Remote Config keys, and AdMob ids live in [`FIREBASE_SETUP.md`](FIREBASE_SETUP.md).

`main.dart` calls `FirebaseBootstrap.init()` and then `AdsComposition.create`. `useRealAds` is true only when Firebase started and the AdMob app id plus rewarded unit id are non-empty. Otherwise `create` keeps `StaticAdsRemoteConfig`, `FakeAdsGateway` (a completed watch counts as earned), and `FakeBannerAdsPort`. It does not throw.

Debug builds may substitute Google's sample ad unit ids when dart-defines are empty. That still leaves the fake path until Firebase options exist. Release builds do not substitute sample unit ids.

## Remote Config keys

Defaults match `AdsPolicy.defaults` in `lib/domain/ads/entities/ads_entities.dart`. `StaticAdsRemoteConfig` serves them until Firebase is connected. `AdsPolicyMapper` applies the same defaults when a Firebase value is missing. Changing `n_free` after an install does not re-seed a quota that is already initialized.

| Key | Type | Default | Notes |
|---|---|---|---|
| `ads_enabled` | bool | `true` | `false` is the kill switch: unlimited logging, banners hidden |
| `banner_enabled` | bool | `true` | Dashboard and History |
| `n_free` | int | `3` | First-run grant only |
| `n_per_reward` | int | `3` | Added after a successful rewarded watch |
| `reward_timeout_ms` | int | `15000` | Passed to the gateway as a `Duration` |

Kill switch without Firebase: construct a `StaticAdsRemoteConfig` and call `setPolicy` with `adsEnabled: false` (other fields from `AdsPolicy.defaults`). Use cases treat `adsEnabled: false` as unlimited and do not call the gateway. `NoOpAdsGateway` is the gateway that always returns `RewardOutcome.failed` if you want a non-granting rewarded call while ads are off.

## IDs

Unit ids are `--dart-define` values (`TANKFUL_ADMOB_APP_ID_ANDROID`, `TANKFUL_ADMOB_APP_ID_IOS`, `TANKFUL_ADMOB_REWARDED_*`, `TANKFUL_ADMOB_BANNER_*`), usually via `--dart-define-from-file=ads_config.json` (see `ads_config.example.json`). Like OAuth client ids, AdMob unit ids ship inside the app binary. Google's sample ids remain available for debug-only fallback when defines are empty — see [`FIREBASE_SETUP.md`](FIREBASE_SETUP.md).

The native app id is separate from the Dart defines, because the Mobile Ads SDK reads it before Dart runs:

- Android: `android/app/src/main/AndroidManifest.xml` — `com.google.android.gms.ads.APPLICATION_ID` via the Gradle placeholder `adMobAppId`. Default is Google's sample app id so an unconfigured build can launch. Override with `-PTANKFUL_ADMOB_APP_ID=…` for a real app.
- iOS: `ios/Runner/Info.plist` — `GADApplicationIdentifier` (sample id until you replace it).

## Swap Static → Firebase and Fake → AdMob

This is already wired. It stays on fakes until the setup doc is done.

1. `firebase_core`, `firebase_auth`, `firebase_remote_config`, `firebase_analytics`, `firebase_crashlytics`, and `google_mobile_ads` are in `pubspec.yaml`.
2. `FirebaseAdsRemoteConfig` (`lib/data/ads/config/firebase_ads_remote_config.dart`) reports `isConfigured` when `Firebase.apps` is not empty. `refresh` sets defaults, then `fetchAndActivate`. Mapping goes through `AdsPolicyMapper`.
3. `AdMobAdsGateway` (`lib/data/ads/gateways/admob_ads_gateway.dart`) reports `isConfigured` when the app id and rewarded unit id are non-empty. `showRewardedUnlock` honors the timeout and maps the SDK callbacks to `RewardOutcome`.
4. `AdMobBannerAdsPort` (`lib/data/ads/gateways/admob_banner_ads_port.dart`) loads the banner unit. `BannerAdSlot` asks that port for the platform widget. `FakeBannerAdsPort` remains the fallback and reports unavailable, so the slot stays collapsed.
5. `AdsComposition.create` selects the real stack only when Firebase and AdMob are both configured. A `useRealAds: true` call with nothing configured falls back to static config and fakes.
6. When `ads_enabled` is false, use cases grant unlimited logging from the policy alone.

`AdsComposition.memory` stays on in-memory fakes for tests. It does not read `useRealAds`.
