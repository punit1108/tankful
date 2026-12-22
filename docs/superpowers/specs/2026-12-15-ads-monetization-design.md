# Tankful Ads Monetization (v1) — Design Spec

**Date:** 2026-12-15  
**Status:** Approved  
**Market:** Personal India drivers (bike + car, km/L, PUC/CNG roadmap later)  
**Monetization v1:** Freemium + restrained ads (no IAP yet)  
**Follow-ups (out of scope):** Remove ads IAP, Tankful Pro (OCR, cost log, reminders, CNG/EV)

---

## 1. Goals

1. Earn revenue without destroying the 15-second fill-up habit.
2. Keep the free core excellent: browse, history, settings, garage, backup, export, widget display.
3. Soft-gate **starting a new fill-up** behind a rewarded unlock when quota is empty.
4. Architecture that survives AdMob → mediation, Remote Config key wiring, and future Remove ads / Pro without UI rewrites.
5. Thread-safe, testable, Clean Architecture + MVVM-friendly layering on top of today’s `AppState` / `FuelStore` world.

### Non-goals (v1)

- In-app purchases / Remove ads / Pro feature pack  
- Interstitials after save (users kill the app)  
- Ads on Refuel form, save confirmation, or first-launch empty CTA spam  
- Selling fill-up data / personalized ad targeting from fuel logs  
- Firebase Analytics / mediation networks (optional later)  
- Hard-coding production AdMob / RC keys in the first PR (stub + inject at integration end)

---

## 2. Product rules (approved)

| Rule | Detail |
|---|---|
| Free forever | Dashboard, History, Settings, vehicles, existing data, backup/export |
| Soft lock | Only **Log fuel** entry points require unlock quota |
| Dismissible | User can close the unlock sheet; rest of app stays usable; can retry anytime |
| Quota grant | New install → `n_free` unlocks (default 3) |
| Reward | Completed rewarded ad → `+n_per_reward` (default 3), then open Refuel |
| Consume | Decrement on **successful save** of a **new** fill-up (not on open/cancel; not on edit) |
| Banner / native | One small unit on Dashboard and History only |
| Kill switch | `ads_enabled=false` → unlimited logging, no banners |
| Fail soft | Ad load/show failure → stay soft-locked, allow retry; never hang forever |

**Entry points that must check quota**

- FAB “Log fuel”  
- Empty-dashboard primary CTA  
- Home-widget / deep-link `tankful://refuel`  
- Any other navigator push to `RefuelScreen` for a **new** fill-up  

**Does not consume / does not require unlock**

- Editing an existing fill-up  
- Demo data load  
- Import / Drive merge applying fill-ups  

---

## 3. Architecture

### 3.1 Principles

- **Clean Architecture** dependency rule: UI → Presentation → Domain ← Data. Domain has zero Flutter / AdMob / Firebase imports.
- **MVVM** at the UI edge: Screens/widgets bind to ViewModels (`ChangeNotifier` or `Listenable`), not to AdMob or prefs directly.
- **Use cases** own application rules (can log? unlock? consume?). ViewModels call use cases; they do not embed business policy.
- **Ports & adapters:** Domain defines `AdsGateway`, `UnlockQuotaRepository`, `AdsRemoteConfig`. Data implements them; UI never sees AdMob types.
- **Composition root:** Wire concrete adapters in `main.dart` / a small `injection.dart`. Tests swap fakes.
- **Future-centric:** Same ports support Remove ads (quota unlimited when entitlement active) and Pro without changing use-case signatures.

### 3.2 Layer map

```
lib/
  domain/ads/
    entities/          UnlockQuota, AdsPolicy, RewardOutcome
    repositories/      unlock_quota_repository.dart (port)
    gateways/          ads_gateway.dart (port)
    config/            ads_remote_config.dart (port)
    usecases/          get_unlock_status.dart
                       ensure_can_start_refuel.dart
                       consume_unlock_on_save.dart
                       unlock_via_rewarded_ad.dart
                       watch_ads_policy.dart

  data/ads/
    repositories/      prefs_unlock_quota_repository.dart
    gateways/          admob_ads_gateway.dart
                       no_op_ads_gateway.dart
                       fake_ads_gateway.dart          (tests)
    config/            firebase_ads_remote_config.dart
                       static_ads_remote_config.dart  (defaults until keys wired)
    dto/               unlock_quota_dto.dart

  presentation/ads/
    unlock_quota_view_model.dart
    unlock_sheet.dart
    banner_ad_slot.dart
    refuel_gate.dart              # shared entry: try start refuel

  # Existing app layers remain; thin hooks only:
  state/app_state.dart            # calls ConsumeUnlockOnSave after new upsert
  ui/home_shell.dart              # uses RefuelGate instead of raw pushNamed
```

Do **not** dump ads logic into `AppState`. `AppState` stays the fuel/vehicle source of truth; it only invokes `ConsumeUnlockOnSave` after a successful **new** fill-up.

### 3.3 Domain entities

```dart
enum RewardOutcome { earned, dismissed, failed, timedOut }

class UnlockQuota {
  const UnlockQuota({
    required this.remaining,
    required this.initialized,
  });
  final int remaining;      // >= 0 when ads on; ignored when unlimited
  final bool initialized;   // first-run seed applied
}

class AdsPolicy {
  const AdsPolicy({
    required this.adsEnabled,
    required this.bannerEnabled,
    required this.nFree,
    required this.nPerReward,
    required this.rewardTimeout,
  });
  final bool adsEnabled;
  final bool bannerEnabled;
  final int nFree;
  final int nPerReward;
  final Duration rewardTimeout;

  bool get isUnlimited => !adsEnabled;
}

class UnlockStatus {
  const UnlockStatus({
    required this.canStartRefuel,
    required this.remaining,
    required this.policy,
  });
  final bool canStartRefuel;
  final int remaining; // display; 0 when blocked
  final AdsPolicy policy;
}
```

### 3.4 Ports (interfaces)

**`UnlockQuotaRepository`**
- `Future<UnlockQuota> read()`
- `Future<void> write(UnlockQuota quota)`
- Must be safe under concurrent callers (see Threading).

**`AdsRemoteConfig`**
- `AdsPolicy current`
- `Stream<AdsPolicy> watch()` — emits on fetch/activate
- `Future<void> refresh()` — best-effort; never throws to UI

**`AdsGateway`** (rewarded + lifecycle only — no Flutter types)
- `Future<void> initialize()`
- `Future<RewardOutcome> showRewardedUnlock({required Duration timeout})`

**`BannerAdsPort`** (presentation/data boundary — Flutter allowed only in the adapter behind this port)
- `Future<BannerLoadResult> load({required AdsBannerPlacement placement})`
- `void dispose()`
- Presentation owns `BannerAdSlot` widget; it calls this port and embeds the platform view the adapter exposes via a small `BannerPlatformView` typedef/`WidgetBuilder` callback registered at composition root.
- Domain and use cases **never** import `google_mobile_ads` or `flutter/material.dart`.

### 3.5 Use cases

| Use case | Responsibility |
|---|---|
| `GetUnlockStatus` | Read quota + policy → `UnlockStatus` |
| `EnsureCanStartRefuel` | If unlimited or remaining > 0 → allow; else → `needsReward` |
| `UnlockViaRewardedAd` | Show rewarded via gateway; on `earned` grant `nPerReward` and persist; return outcome |
| `ConsumeUnlockOnSave` | If ads enabled and fill-up is **new** (not edit) → decrement remaining (floor 0) |
| `WatchAdsPolicy` | Expose policy stream for ViewModel / banner visibility |

**Grant on first read:** If `!initialized` and ads enabled, seed `remaining = nFree`, `initialized = true`. If policy later sets `adsEnabled=false`, status is unlimited without wiping stored remaining (so re-enabling ads restores prior counter).

**Consume rule (mandatory):** `AppState.upsert` detects create vs update (`id` absent from current list). Only creates call `ConsumeUnlockOnSave`. No per-session id map required.

### 3.6 Presentation (MVVM)

**`UnlockQuotaViewModel`** (`ChangeNotifier`)
- Inputs: use cases + policy stream  
- State: `UnlockStatus`, `isShowingReward`, `lastError`  
- Commands: `refresh()`, `requestStartRefuel()` → result enum `{ proceed, showUnlockSheet }`, `watchAdToUnlock()` → on success notify caller to open Refuel  
- UI subscribes via existing `ListenableBuilder` / `AnimatedBuilder` patterns  

**`RefuelGate`**
- Single function/widget used by HomeShell, empty dashboard, widget deep-link handler  
- Asks ViewModel; shows modal unlock sheet; never duplicates quota logic  

**Banner**
- `BannerAdSlot(placement: dashboard | history)` reads `bannerEnabled && adsEnabled` from ViewModel/policy  
- Loads lazily when scrolled into view if easy; otherwise on screen open  
- Dispose controllers in `State.dispose`

### 3.7 Design patterns

| Pattern | Where |
|---|---|
| Ports & adapters | `AdsGateway`, repositories, remote config |
| Use case / interactor | Domain application services above |
| Repository | Quota persistence |
| Strategy / Null Object | `AdMobAdsGateway` vs `NoOpAdsGateway` when disabled |
| Facade | `RefuelGate` for all entry points |
| Observer | Policy `Stream` → ViewModel → UI |
| Dependency injection | Constructor injection at composition root |
| DTO mapping | Prefs JSON ↔ `UnlockQuota` |

---

## 4. Threading & concurrency (strict)

Flutter note: UI and most plugins are main-isolate. Still design for **safe async** and a possible background isolate later.

1. **Single-writer quota**  
   - All quota mutations go through one `UnlockQuotaStore` (data layer) that serializes operations with an internal `Lock` / chain of `Future`s (`_queue = _queue.then(...)`) so concurrent `consume` + `grant` cannot interleave corrupt reads.  
   - Never read-modify-write prefs from two call sites without that queue.

2. **Main isolate for ads UI**  
   - `showRewardedUnlock` and banner create/load/show **must** run on the main isolate (AdMob requirement). Use cases call the gateway on the caller’s isolate (UI); do not `compute()` AdMob.

3. **Remote Config**  
   - Network fetch off the critical path: `unawaited(refresh())` after startup (same spirit as today’s `BackupService.init`).  
   - Apply activated values on main isolate; emit on policy stream.  
   - UI must render with **defaults** before first fetch completes.

4. **No blocking the UI isolate**  
   - Prefs I/O is async (`SharedPreferencesAsync` already).  
   - Reward timeout via `Future.any([adFuture, Future.delayed(timeout)])` — cancel/ignore late completions.

5. **Lifecycle**  
   - Pause/resume: dispose banners when route not visible if recommended by AdMob; recreate on return.  
   - App backgrounded mid-reward: map SDK cancel/fail callbacks to `dismissed` / `failed`; never grant without an explicit reward/`earned` callback.

6. **Widget deep link cold start**  
   - `main.dart` already may set `openRefuelOnStart`. Gate must run **after** quota repo + policy defaults are ready (await quota read; don’t await RC network).

---

## 5. Persistence

**Key:** `tankful.ads.quota.v1` (JSON in `SharedPreferencesAsync`)

```json
{
  "remaining": 3,
  "initialized": true,
  "version": 1
}
```

- Independent of fill-up backup snapshot (quota is device monetization state, not user fuel history).  
- **Not** merged via Google Drive.  
- Clearing app data resets quota (expected).  
- Demo data / import does not reset or consume unlocks.

Optional future field (reserve in schema comments only for v1): `removeAdsEntitlement` — unused until IAP.

---

## 6. Remote Config (wire keys last)

Defaults live in `StaticAdsRemoteConfig` / embedded defaults so the feature works before Firebase is connected.

| Key | Type | Default | Notes |
|---|---|---|---|
| `ads_enabled` | bool | `true` | Kill switch / unlimited logging |
| `banner_enabled` | bool | `true` | Dashboard + History |
| `n_free` | int | `3` | First-run grant |
| `n_per_reward` | int | `3` | Per successful reward |
| `reward_timeout_ms` | int | `15000` | Gateway timeout |

**Integration end task (explicit):** add Firebase + AdMob app IDs, unit IDs (Android/iOS), RC project, and swap `StaticAdsRemoteConfig` → `FirebaseAdsRemoteConfig`, `NoOp`/`Fake` → `AdMobAdsGateway` in the composition root. Until then, `FakeAdsGateway` can auto-earn in debug and `NoOp` when `ads_enabled` is false.

---

## 7. UI / UX

### Unlock sheet
- Title: e.g. “Unlock more fill-ups”  
- Body: “Watch a short ad to unlock the next {n} logs.”  
- Primary: “Watch ad”  
- Secondary: “Not now” (dismiss)  
- While loading: progress; disable double-tap  
- On fail: snackbar “Ad unavailable — try again”  

### Banner
- Inline card near the bottom of Dashboard / History scroll content (above bottom inset / FAB clearance). Not a sticky overlay on the FAB.  
- Respect system text scaling; hide if load fails.

### Copy locale
- English first; structure strings for later `intl` / ARB if the app adds them. India-first tone, short.

---

## 8. Edge cases

| Case | Behavior |
|---|---|
| Widget opens refuel, quota 0 | Show unlock sheet on top of home; after earn → push Refuel |
| User cancels Refuel | No consume |
| Edit existing fill-up | No gate, no consume |
| `ads_enabled` flips true→false | Immediate unlimited; banners hide |
| `ads_enabled` flips false→true | Resume stored remaining |
| `n_free` changes in RC after init | Does **not** re-seed existing installs (avoid surprise grants/revokes); only affects new `initialized=false` |
| Multi-vehicle | Quota is per install, not per vehicle |
| Offline | Soft lock remains; Watch fails softly |
| Tests / CI | `FakeAdsGateway` + in-memory quota repo; no native ads |

---

## 9. Testing strategy

1. **Domain unit tests** (pure Dart): seeding, consume floor 0, grant, unlimited policy, ensure/can-start matrix, concurrent consume/grant via fake repo with delay.  
2. **ViewModel tests:** sheet vs proceed; dismiss; reward earned opens path; fail keeps lock.  
3. **Widget tests:** RefuelGate shows sheet; banner slot hidden when `banner_enabled=false`.  
4. **No golden dependency on AdMob** in CI.

---

## 10. Rollout plan

1. Land architecture + fake/no-op gateways + quota + UI gate with defaults (feature visible in debug).  
2. Integrate AdMob + Firebase RC keys (final step).  
3. Internal dogfood on Android + iOS; tune `n_free` / `n_per_reward` via RC.  
4. Later PR: Remove ads IAP → entitlement port → `GetUnlockStatus` returns unlimited when owned.

---

## 11. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Soft lock feels hostile | Generous defaults (3+3); dismissible; never block browsing |
| AdMob policy / invalid traffic | Only user-initiated rewarded; no auto-play on launch |
| Quota desync | Serialized store; consume only on new save |
| Architecture drift into AppState | Code review rule: ads only via use cases + RefuelGate |
| Key delay | Static defaults + fake gateway so development continues |

---

## 12. Decisions log

| Decision | Choice |
|---|---|
| First paying persona | India personal drivers |
| v1 money | Ads only (Remove ads later) |
| Banner | Dashboard + History |
| Video | Rewarded unlock before next logs (not post-save) |
| Lock style | Soft (B) — dismissible |
| Architecture approach | Ports + use cases + MVVM (Approach 2) |
| Consume timing | Successful **new** fill-up save |
| Keys | Integrate at end |

---

## 13. Approval

- [x] Product rules (section 1 / §2)  
- [x] Approach 2 ports & adapters  
- [x] Full spec review (this document)  
- [x] Implementation plan (`writing-plans`) after approval  
