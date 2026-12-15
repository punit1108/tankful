# Firebase Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Ship one Firebase hub — Auth (Google), Remote Config, Drive backup on that Auth, Crashlytics, Analytics, and live AdMob — on top of the existing ads soft-lock ports.

**Architecture:** `firebase_core` once at startup; Auth-backed `BackupAuth`; `FirebaseAdsRemoteConfig` + `AdMobAdsGateway` + AdMob banner port; thin Analytics/Crashlytics wrappers; keep domain ports. Dev builds without config files fall back to fakes.

**Tech Stack:** Flutter 3.50, `firebase_core`, `firebase_auth`, `firebase_remote_config`, `firebase_analytics`, `firebase_crashlytics`, `google_mobile_ads`, existing `google_sign_in` + `googleapis` for Drive scopes/API.

**Spec:** `docs/superpowers/specs/2026-12-16-firebase-phase1-design.md`  
**Depends on:** ads soft-lock already on `feature/ads-monetization`

## Global Constraints

- No fill-up / odometer / notes / email in Analytics event params  
- Domain ads layer stays free of Firebase/AdMob imports  
- `BackupAuth` port stays; only the implementation changes  
- Main-isolate for AdMob UI; RC fetch off critical path  
- Do not commit secrets; document required console files in `docs/FIREBASE_SETUP.md`  
- Do not git commit unless the user asks  
- Kill switch: RC `ads_enabled=false` → unlimited logging, no banners  

---

## File map (new / major)

| Path | Role |
|---|---|
| `docs/FIREBASE_SETUP.md` | Console steps: project, Auth, AdMob link, RC keys, plist/json |
| `lib/data/firebase/firebase_bootstrap.dart` | `initializeApp`, Crashlytics/Analytics setup |
| `lib/data/firebase/firebase_google_backup_auth.dart` | `BackupAuth` via Firebase Auth + Drive scopes |
| `lib/data/ads/config/firebase_ads_remote_config.dart` | Real RC → `AdsPolicy` |
| `lib/data/ads/gateways/admob_ads_gateway.dart` | Rewarded |
| `lib/data/ads/gateways/admob_banner_ads_port.dart` | Banner |
| `lib/ads/ads_composition.dart` | Prefer real when configured |
| `lib/main.dart` | Bootstrap order |
| `android/` + `ios/` | google-services, AdMob app IDs |
| `PRIVACY.md` | Disclose Auth/Analytics/Crashlytics/AdMob if needed |

---

### Task 1: Docs + package scaffolding + bootstrap stub

**Files:** Create `docs/FIREBASE_SETUP.md`; update `docs/ADS_SETUP.md` cross-links; add pubspec deps; `firebase_bootstrap.dart` that no-ops or initializes when options exist.

- [ ] **Step 1:** Add to `pubspec.yaml`: `firebase_core`, `firebase_auth`, `firebase_remote_config`, `firebase_analytics`, `firebase_crashlytics`, `google_mobile_ads` (compatible versions). `flutter pub get`.
- [ ] **Step 2:** Write `docs/FIREBASE_SETUP.md` with: create project, enable Google Auth, Android SHA-1, iOS URL schemes, download `google-services.json` / `GoogleService-Info.plist`, link AdMob, create rewarded+banner units, RC keys table (copy from ads spec), where to put files (and gitignore if required).
- [ ] **Step 3:** `FirebaseBootstrap.init()` — if default Firebase options missing, return `FirebaseBootstrapResult(configured: false)`; else `Firebase.initializeApp()`, enable Crashlytics collection in non-debug (or always with debug override), Analytics.
- [ ] **Step 4:** Call bootstrap from `main` before ads composition; if not configured, keep `useRealAds: false`.
- [ ] **Step 5:** `flutter test` still green (fakes path).

---

### Task 2: Firebase Remote Config → AdsPolicy

**Files:** Implement `FirebaseAdsRemoteConfig`; unit-test mapping with fake/mock if possible, or a thin pure mapper `AdsPolicy fromRemoteMap(Map)`.

- [ ] **Step 1:** Extract pure `AdsPolicy AdsPolicyMapper.fromRemote({required bool adsEnabled, ...})` with defaults for missing keys.
- [ ] **Step 2:** Test mapper defaults and overrides.
- [ ] **Step 3:** Implement `FirebaseAdsRemoteConfig`: setDefaults from `AdsPolicy.defaults`, `fetchAndActivate` in `refresh()`, `watch()` via periodic or `onConfigUpdated` if available, `isConfigured` true after Firebase app ready.
- [ ] **Step 4:** Wire composition: when bootstrap configured + RC ready → use Firebase RC.

---

### Task 3: AdMob rewarded + banner

**Files:** `AdMobAdsGateway`, `AdMobBannerAdsPort`; platform app IDs; dart-defines for unit IDs (e.g. `TANKFUL_ADMOB_REWARDED_ANDROID`, …) or `ads_config.json` gitignored example.

- [ ] **Step 1:** Document unit ID defines in `FIREBASE_SETUP.md` / `ADS_SETUP.md`.
- [ ] **Step 2:** Implement rewarded `showRewardedUnlock` with timeout `Future.any`; map SDK callbacks → `RewardOutcome`.
- [ ] **Step 3:** Implement banner load/dispose for dashboard/history placements; `BannerAdSlot` already collapses on fail.
- [ ] **Step 4:** AndroidManifest `APPLICATION_ID` + iOS `GADApplicationIdentifier` (from defines or setup doc placeholders).
- [ ] **Step 5:** Composition `useRealAds: true` only when bootstrap + unit IDs present; else fake.
- [ ] **Step 6:** Widget/unit tests stay on fakes; add gateway test with a fake SDK wrapper if introduced.

---

### Task 4: Firebase Auth + Drive backup

**Files:** `FirebaseGoogleBackupAuth` implementing `BackupAuth`; switch `main` / backup wiring; keep tests on `FakeAuth`.

- [ ] **Step 1:** Implement sign-in: Firebase Google provider → ensure Drive `appdata` authorized (use `google_sign_in` authorization for scopes linked to same account / serverClientId as today).
- [ ] **Step 2:** `restoreSession` / `authHeaders` / `discardToken` / `signOut` parity with current behavior (Android silent authorize-only path where possible).
- [ ] **Step 3:** Wire `BackupService(..., auth: FirebaseGoogleBackupAuth())` when Firebase configured; else keep `GoogleBackupAuth` for non-Firebase builds OR always require Firebase once Phase 1 lands (prefer: Firebase path when configured, legacy fallback when not — smoother dogfood).
- [ ] **Step 4:** Manual QA checklist in `FIREBASE_SETUP.md`: first sign-in, silent restore, sync, sign-out, revoke.
- [ ] **Step 5:** Existing `test/backup_test.dart` / sync tests still use `FakeAuth` — no break.

---

### Task 5: Analytics + Crashlytics events + privacy

**Files:** `lib/data/firebase/tankful_telemetry.dart`; call sites (gate reward earned/failed, backup enabled); `PRIVACY.md`.

- [ ] **Step 1:** Wrapper methods: `logEvent(name, params)` stripping disallowed keys; `recordError`.
- [ ] **Step 2:** Events: `ads_reward_earned`, `ads_reward_dismissed`, `ads_reward_failed`, `ads_gate_shown`, `backup_sign_in_success`, `backup_sign_in_canceled` — params: platform, outcome only.
- [ ] **Step 3:** Crashlytics: `FlutterError.onError` + `PlatformDispatcher.instance.onError` hook in bootstrap.
- [ ] **Step 4:** Update `PRIVACY.md` for Firebase Auth, Analytics, Crashlytics, AdMob.
- [ ] **Step 5:** `flutter test` + `flutter analyze` clean on touched files.

---

### Task 6: Integration verification

- [ ] **Step 1:** Android device: Auth + Drive sync + rewarded gate + banner + force test crash (debug only)  
- [ ] **Step 2:** iOS simulator: Auth + RC fetch + ads test IDs  
- [ ] **Step 3:** RC kill switch `ads_enabled=false` live check  
- [ ] **Step 4:** Mark checklist in design spec success criteria  

---

## Spec coverage

| Requirement | Task |
|---|---|
| Google Auth | 4 |
| Remote Config | 2 |
| Drive backup | 4 |
| Crashlytics | 1, 5 |
| Analytics | 5 |
| AdMob | 3 |
| Soft-lock ports preserved | 2–3 |
| Privacy | 5 |

## Execution handoff

Plan: `docs/superpowers/plans/2026-12-16-firebase-phase1.md`  
Design: `docs/superpowers/specs/2026-12-16-firebase-phase1-design.md`

**Approve this Phase 1 plan?** Then choose:

1. **Subagent-Driven** (recommended)  
2. **Inline** in this session  

**Blocker before real ads/Auth work:** Firebase project files (`google-services.json`, `GoogleService-Info.plist`) + AdMob unit IDs + Auth Google provider enabled in console. Implementation can scaffold without them; device QA needs them.
