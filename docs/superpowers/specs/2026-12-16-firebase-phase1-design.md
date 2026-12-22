# Tankful Firebase Phase 1 — Design Spec

**Date:** 2026-12-16 (Asia/Calcutta)  
**Status:** Approved — implementing  
**Branch:** `feature/ads-monetization` (extends ads soft-lock work)

## Goal

One Firebase project as the hub for Phase 1:

1. **Google authentication** — Firebase Auth (Google provider)  
2. **Remote Config** — ads policy (`n_free`, `n_per_reward`, kill switch, banners)  
3. **Drive backup** — same Google account, `drive.appdata` (Auth-backed; keep `BackupAuth` port)  
4. **Crashlytics**  
5. **Analytics** — no fill-up / odometer / notes PII  
6. **AdMob** — rewarded unlock + Dashboard/History banners (real SDK)

Existing ads Clean Architecture (ports / use cases / `RefuelGate`) stays; swap fakes → real adapters.

## Non-goals (Phase 1)

- Remove-ads IAP / Pro entitlements server  
- Firestore user documents / family sharing  
- Ad mediation networks  
- Changing mileage / fuel domain logic  

## Architecture

```
main.dart
  → Firebase.initializeApp()
  → Crashlytics / Analytics bootstrap
  → AdsComposition(useRealAds: true when configured)
       Remote Config → AdsPolicy
       AdMob → AdsGateway + BannerAdsPort
  → BackupService(auth: FirebaseGoogleBackupAuth)  // implements BackupAuth

lib/domain/…          unchanged ports where possible
lib/data/firebase/    new: app init, auth facade, analytics/crash wrappers
lib/data/ads/         real FirebaseAdsRemoteConfig, AdMobAdsGateway, AdMobBannerAdsPort
lib/sync/             BackupAuth implementation switches to Auth + Google scopes
```

### Auth + Drive

- Interactive backup sign-in: Firebase Auth `signInWithProvider(GoogleAuthProvider)` (or platform Google → `signInWithCredential`).  
- After Auth success: obtain Google access token / authorize `drive.appdata` (reuse `google_sign_in` authorization APIs where needed — common pattern with Firebase Auth).  
- `BackupAuth` interface **unchanged**; replace `GoogleBackupAuth` body or add `FirebaseGoogleBackupAuth` and wire in `main`.  
- Silent restore: Firebase current user + silent Drive token for that email.  
- Sign-out: Firebase signOut + revoke Drive / GoogleSignIn as today.  
- Client IDs: keep `google_config.json` / dart-defines; add Firebase `google-services.json` + `GoogleService-Info.plist` (gitignored or team-provided — document in ADS/FIREBASE setup).

### Remote Config

- Keys exactly as ads spec: `ads_enabled`, `banner_enabled`, `n_free`, `n_per_reward`, `reward_timeout_ms`.  
- Fetch/activate off critical path (`unawaited` after start); defaults until fetch completes.  

### AdMob

- App IDs in AndroidManifest / Info.plist.  
- Rewarded + banner unit IDs via dart-define or config file (same spirit as Google client IDs).  
- Main-isolate only; honor reward timeout; fail soft.  

### Analytics / Crashlytics

- Enable collection whenever Firebase starts, including debug builds; respect future opt-out if Settings adds it (optional Phase 1: always on with privacy policy already covering analytics language — check PRIVACY.md).  
- Log high-level events only: `backup_enabled`, `ad_reward_earned`, `ad_reward_failed`, `refuel_gate_shown` — **never** odometer, volumes, notes, emails in params.  
- Crashlytics: set custom keys for ads_enabled / build mode only; no PII.  

## Privacy

- Update `PRIVACY.md` if needed: Firebase Analytics/Crashlytics + AdMob + Auth.  
- Drive data remains in user’s appdata folder.  

## Rollout flags

- `ads_enabled` RC kill switch.  
- If Firebase/AdMob not configured in a build → keep current fake/static path (dev machines without plist).  
- Backup remains optional in Settings.  

## Success criteria

- [ ] Cold start initializes Firebase without blocking first frame unduly  
- [ ] Settings → Backup sign-in uses Auth; Drive sync still merges  
- [ ] Soft-lock uses real rewarded ads when quota empty  
- [ ] Banners on Dashboard/History when RC allows  
- [ ] RC can disable ads without app update  
- [ ] Crashes appear in Crashlytics; key events in Analytics  
- [ ] Existing tests pass with fakes; new adapter tests / fakes for Auth  

## Decisions

| Topic | Choice |
|---|---|
| Phase 1 contents | Auth + RC + Drive + Crashlytics + Analytics + AdMob |
| Drive API | Keep; Auth becomes identity front-door |
| Ads architecture | Keep ports; real adapters |
| Pro / IAP | Later |
