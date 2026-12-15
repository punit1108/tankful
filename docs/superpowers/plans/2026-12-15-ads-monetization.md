# Ads Monetization (v1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Soft-gate new fill-up logging behind a rewarded-ad unlock quota, with Dashboard/History banners, using Clean Architecture + MVVM ports so AdMob/Remote Config keys can be wired last.

**Architecture:** Domain use cases + ports (`AdsGateway`, `BannerAdsPort`, `UnlockQuotaRepository`, `AdsRemoteConfig`); data adapters (prefs + fake/no-op/static); presentation `UnlockQuotaViewModel` + `RefuelGate`; thin hooks in `AppState.upsert` (consume on create) and UI entry points. No ads logic inside mileage/fuel domain.

**Tech Stack:** Flutter 3.50 / Dart 3.14, existing `ChangeNotifier` + `SharedPreferencesAsync`, `flutter_test`. AdMob (`google_mobile_ads`) + Firebase Remote Config deferred to final integration task (stubs until then).

**Spec:** `docs/superpowers/specs/2026-12-15-ads-monetization-design.md`

## Global Constraints

- Soft lock only on **new** Log fuel entry points; dismissible; rest of app free
- Consume unlock only on successful **create** fill-up save (not edit/cancel/import/demo)
- Banner/native only on Dashboard + History; never on Refuel
- `ads_enabled=false` → unlimited logging, no banners
- Domain layer: no `flutter/material.dart`, no `google_mobile_ads`, no Firebase
- Quota mutations serialized (single-writer queue)
- Ads UI on main isolate; reward timeout via `Future.any`
- Production AdMob/RC keys integrated only in the final task
- Do **not** git commit unless the user explicitly asks

---

## File structure

| Path | Responsibility |
|---|---|
| `lib/domain/ads/entities/ads_entities.dart` | `RewardOutcome`, `UnlockQuota`, `AdsPolicy`, `UnlockStatus`, `StartRefuelDecision`, `AdsBannerPlacement` |
| `lib/domain/ads/repositories/unlock_quota_repository.dart` | Port |
| `lib/domain/ads/gateways/ads_gateway.dart` | Port (rewarded) |
| `lib/domain/ads/gateways/banner_ads_port.dart` | Port (banner load/dispose) |
| `lib/domain/ads/config/ads_remote_config.dart` | Port |
| `lib/domain/ads/usecases/*.dart` | Use cases |
| `lib/data/ads/repositories/prefs_unlock_quota_repository.dart` | Prefs + write queue |
| `lib/data/ads/repositories/memory_unlock_quota_repository.dart` | Tests |
| `lib/data/ads/config/static_ads_remote_config.dart` | Defaults (+ optional override) |
| `lib/data/ads/gateways/fake_ads_gateway.dart` | Tests / debug earn |
| `lib/data/ads/gateways/no_op_ads_gateway.dart` | Disabled / pre-keys |
| `lib/data/ads/gateways/fake_banner_ads_port.dart` | Tests |
| `lib/presentation/ads/unlock_quota_view_model.dart` | MVVM |
| `lib/presentation/ads/refuel_gate.dart` | Shared entry facade |
| `lib/presentation/ads/unlock_sheet.dart` | Modal UI |
| `lib/presentation/ads/banner_ad_slot.dart` | Dashboard/History slot |
| `lib/presentation/ads/ads_scope.dart` | InheritedWidget for VM |
| `lib/ads/ads_composition.dart` | Composition root helpers |
| `lib/state/app_state.dart` | Hook consume on create |
| `lib/app.dart` / `lib/main.dart` | Wire scope + gate cold start |
| `lib/ui/home_shell.dart` | FAB / dashboard via RefuelGate |
| `lib/ui/dashboard_screen.dart` | Banner slot |
| `lib/ui/history_screen.dart` | Banner slot |
| `test/ads/*` | Domain, VM, gate tests |

---

### Task 1: Domain entities + ports

**Files:**
- Create: `lib/domain/ads/entities/ads_entities.dart`
- Create: `lib/domain/ads/repositories/unlock_quota_repository.dart`
- Create: `lib/domain/ads/gateways/ads_gateway.dart`
- Create: `lib/domain/ads/gateways/banner_ads_port.dart`
- Create: `lib/domain/ads/config/ads_remote_config.dart`
- Test: `test/ads/ads_entities_test.dart`

**Interfaces:**
- Produces: types and ports consumed by all later tasks

- [ ] **Step 1: Write entities file**

```dart
// lib/domain/ads/entities/ads_entities.dart
enum RewardOutcome { earned, dismissed, failed, timedOut }

enum AdsBannerPlacement { dashboard, history }

enum StartRefuelDecision { proceed, needsReward }

class UnlockQuota {
  const UnlockQuota({required this.remaining, required this.initialized});
  final int remaining;
  final bool initialized;
  UnlockQuota copyWith({int? remaining, bool? initialized}) => UnlockQuota(
        remaining: remaining ?? this.remaining,
        initialized: initialized ?? this.initialized,
      );
}

class AdsPolicy {
  const AdsPolicy({
    required this.adsEnabled,
    required this.bannerEnabled,
    required this.nFree,
    required this.nPerReward,
    required this.rewardTimeout,
  });

  static const defaults = AdsPolicy(
    adsEnabled: true,
    bannerEnabled: true,
    nFree: 3,
    nPerReward: 3,
    rewardTimeout: Duration(milliseconds: 15000),
  );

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
  final int remaining;
  final AdsPolicy policy;
}
```

- [ ] **Step 2: Write ports**

```dart
// unlock_quota_repository.dart
import '../entities/ads_entities.dart';
abstract interface class UnlockQuotaRepository {
  Future<UnlockQuota> read();
  Future<void> write(UnlockQuota quota);
}

// ads_gateway.dart
import '../entities/ads_entities.dart';
abstract interface class AdsGateway {
  Future<void> initialize();
  Future<RewardOutcome> showRewardedUnlock({required Duration timeout});
}

// banner_ads_port.dart
import '../entities/ads_entities.dart';
enum BannerLoadStatus { loaded, failed, unavailable }
class BannerLoadResult {
  const BannerLoadResult(this.status);
  final BannerLoadStatus status;
}
abstract interface class BannerAdsPort {
  Future<BannerLoadResult> load({required AdsBannerPlacement placement});
  void dispose();
}

// ads_remote_config.dart
import '../entities/ads_entities.dart';
abstract interface class AdsRemoteConfig {
  AdsPolicy get current;
  Stream<AdsPolicy> watch();
  Future<void> refresh();
}
```

- [ ] **Step 3: Tiny entity test**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

void main() {
  test('AdsPolicy.defaults match spec', () {
    expect(AdsPolicy.defaults.nFree, 3);
    expect(AdsPolicy.defaults.nPerReward, 3);
    expect(AdsPolicy.defaults.isUnlimited, isFalse);
    expect(AdsPolicy.defaults.copyWithUnlimited().isUnlimited, isTrue); // only if you add helper; else:
  });
  test('unlimited when ads disabled', () {
    const p = AdsPolicy(
      adsEnabled: false,
      bannerEnabled: true,
      nFree: 3,
      nPerReward: 3,
      rewardTimeout: Duration(seconds: 15),
    );
    expect(p.isUnlimited, isTrue);
  });
}
```

Fix the test — do **not** call a non-existent `copyWithUnlimited`. Use the inline `AdsPolicy(adsEnabled: false, ...)` only.

- [ ] **Step 4: Run test**

Run: `flutter test test/ads/ads_entities_test.dart`  
Expected: PASS

---

### Task 2: Use cases (TDD)

**Files:**
- Create: `lib/domain/ads/usecases/get_unlock_status.dart`
- Create: `lib/domain/ads/usecases/ensure_can_start_refuel.dart`
- Create: `lib/domain/ads/usecases/unlock_via_rewarded_ad.dart`
- Create: `lib/domain/ads/usecases/consume_unlock_on_save.dart`
- Create: `lib/data/ads/repositories/memory_unlock_quota_repository.dart`
- Create: `lib/data/ads/config/static_ads_remote_config.dart`
- Create: `lib/data/ads/gateways/fake_ads_gateway.dart`
- Test: `test/ads/unlock_usecases_test.dart`

**Interfaces:**
- Consumes: entities + ports from Task 1
- Produces: use case classes with `call(...)` methods

- [ ] **Step 1: Write failing use-case tests** (full file)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/config/static_ads_remote_config.dart';
import 'package:tankful/data/ads/gateways/fake_ads_gateway.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/usecases/consume_unlock_on_save.dart';
import 'package:tankful/domain/ads/usecases/ensure_can_start_refuel.dart';
import 'package:tankful/domain/ads/usecases/get_unlock_status.dart';
import 'package:tankful/domain/ads/usecases/unlock_via_rewarded_ad.dart';

void main() {
  late MemoryUnlockQuotaRepository repo;
  late StaticAdsRemoteConfig config;
  late FakeAdsGateway gateway;

  setUp(() {
    repo = MemoryUnlockQuotaRepository();
    config = StaticAdsRemoteConfig();
    gateway = FakeAdsGateway();
  });

  test('first GetUnlockStatus seeds nFree', () async {
    final status = await GetUnlockStatus(repo: repo, config: config)();
    expect(status.remaining, 3);
    expect(status.canStartRefuel, isTrue);
    expect((await repo.read()).initialized, isTrue);
  });

  test('EnsureCanStartRefuel needsReward at 0', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final d = await EnsureCanStartRefuel(repo: repo, config: config)();
    expect(d, StartRefuelDecision.needsReward);
  });

  test('EnsureCanStartRefuel proceed when ads disabled', () async {
    config = StaticAdsRemoteConfig(AdsPolicy.defaults.copyWith(adsEnabled: false));
    // If no copyWith on AdsPolicy, construct explicitly:
    config = StaticAdsRemoteConfig(const AdsPolicy(
      adsEnabled: false,
      bannerEnabled: false,
      nFree: 3,
      nPerReward: 3,
      rewardTimeout: Duration(milliseconds: 15000),
    ));
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final d = await EnsureCanStartRefuel(repo: repo, config: config)();
    expect(d, StartRefuelDecision.proceed);
  });

  test('UnlockViaRewardedAd grants nPerReward on earned', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    gateway.nextOutcome = RewardOutcome.earned;
    final outcome = await UnlockViaRewardedAd(
      repo: repo, config: config, gateway: gateway,
    )();
    expect(outcome, RewardOutcome.earned);
    expect((await repo.read()).remaining, 3);
  });

  test('UnlockViaRewardedAd does not grant on dismissed', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    gateway.nextOutcome = RewardOutcome.dismissed;
    final outcome = await UnlockViaRewardedAd(
      repo: repo, config: config, gateway: gateway,
    )();
    expect(outcome, RewardOutcome.dismissed);
    expect((await repo.read()).remaining, 0);
  });

  test('ConsumeUnlockOnSave decrements on create only when ads on', () async {
    await repo.write(const UnlockQuota(remaining: 2, initialized: true));
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true);
    expect((await repo.read()).remaining, 1);
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: false);
    expect((await repo.read()).remaining, 1);
  });

  test('ConsumeUnlockOnSave no-op when unlimited', () async {
    config = StaticAdsRemoteConfig(const AdsPolicy(
      adsEnabled: false,
      bannerEnabled: false,
      nFree: 3,
      nPerReward: 3,
      rewardTimeout: Duration(milliseconds: 15000),
    ));
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true);
    expect((await repo.read()).remaining, 1);
  });

  test('concurrent consume/grant does not corrupt remaining', () async {
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    gateway.nextOutcome = RewardOutcome.earned;
    await Future.wait([
      ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true),
      UnlockViaRewardedAd(repo: repo, config: config, gateway: gateway)(),
    ]);
    final left = (await repo.read()).remaining;
    // After consume(1→0) and grant(+3): 3, or grant then consume: 1+3-1=3
    expect(left, anyOf(3, 3));
    expect(left, greaterThanOrEqualTo(0));
    expect(left, lessThanOrEqualTo(4));
  });
}
```

Add `AdsPolicy.copyWith` in entities to keep tests clean:

```dart
AdsPolicy copyWith({
  bool? adsEnabled,
  bool? bannerEnabled,
  int? nFree,
  int? nPerReward,
  Duration? rewardTimeout,
}) => AdsPolicy(
  adsEnabled: adsEnabled ?? this.adsEnabled,
  bannerEnabled: bannerEnabled ?? this.bannerEnabled,
  nFree: nFree ?? this.nFree,
  nPerReward: nPerReward ?? this.nPerReward,
  rewardTimeout: rewardTimeout ?? this.rewardTimeout,
);
```

- [ ] **Step 2: Run tests — expect FAIL** (missing implementations)

Run: `flutter test test/ads/unlock_usecases_test.dart`  
Expected: FAIL (missing libraries)

- [ ] **Step 3: Implement MemoryUnlockQuotaRepository with write queue**

```dart
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/repositories/unlock_quota_repository.dart';

class MemoryUnlockQuotaRepository implements UnlockQuotaRepository {
  UnlockQuota _quota = const UnlockQuota(remaining: 0, initialized: false);
  Future<void> _chain = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final done = _chain.then((_) => action());
    _chain = done.then((_) {}, onError: (_) {});
    return done;
  }

  @override
  Future<UnlockQuota> read() => _serialized(() async => _quota);

  @override
  Future<void> write(UnlockQuota quota) => _serialized(() async {
        _quota = quota;
      });
}
```

- [ ] **Step 4: Implement StaticAdsRemoteConfig**

```dart
import 'dart:async';
import 'package:tankful/domain/ads/config/ads_remote_config.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

class StaticAdsRemoteConfig implements AdsRemoteConfig {
  StaticAdsRemoteConfig([AdsPolicy? initial]) : _policy = initial ?? AdsPolicy.defaults;
  AdsPolicy _policy;
  final _controller = StreamController<AdsPolicy>.broadcast();

  @override
  AdsPolicy get current => _policy;

  @override
  Stream<AdsPolicy> watch() async* {
    yield _policy;
    yield* _controller.stream;
  }

  @override
  Future<void> refresh() async {}

  void setPolicy(AdsPolicy policy) {
    _policy = policy;
    _controller.add(policy);
  }
}
```

- [ ] **Step 5: Implement FakeAdsGateway**

```dart
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/ads_gateway.dart';

class FakeAdsGateway implements AdsGateway {
  RewardOutcome nextOutcome = RewardOutcome.earned;
  int showCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<RewardOutcome> showRewardedUnlock({required Duration timeout}) async {
    showCount++;
    return nextOutcome;
  }
}
```

- [ ] **Step 6: Implement use cases**

`GetUnlockStatus`: read policy; if `isUnlimited` return canStart true with remaining display 0 or stored; else read quota; if !initialized write seeded `nFree`; return status.

`EnsureCanStartRefuel`: status → proceed if canStart else needsReward.

`UnlockViaRewardedAd`: if unlimited return earned without show; else `showRewardedUnlock`; on earned read+write remaining+nPerReward.

`ConsumeUnlockOnSave`: if !isNewFillUp or unlimited return; else remaining = max(0, remaining-1).

All quota write paths that read-modify-write must go through repo's serialized read/write (call read then write inside one use-case; for true atomicity prefer adding `Future<UnlockQuota> update(UnlockQuota Function(UnlockQuota))` on the repo — **add this method to the port and both repos**):

```dart
// On UnlockQuotaRepository:
Future<UnlockQuota> update(UnlockQuota Function(UnlockQuota current) transform);

// Memory + Prefs: run transform inside _serialized
```

Use `update` inside seed / grant / consume.

- [ ] **Step 7: Run tests — expect PASS**

Run: `flutter test test/ads/unlock_usecases_test.dart`  
Expected: PASS

Tighten concurrent test expectation to exact remaining after serialized ops: consume then grant → 3; grant then consume → 3. With queue, order of the two top-level awaits in `Future.wait` still interleaves at await points — `update` serialization guarantees each RMW is atomic, final remaining is **3** if both run (1-1+3 or 1+3-1). Assert `expect(left, 3)`.

---

### Task 3: Prefs unlock quota repository

**Files:**
- Create: `lib/data/ads/repositories/prefs_unlock_quota_repository.dart`
- Test: `test/ads/prefs_unlock_quota_repository_test.dart`

**Interfaces:**
- Consumes: `UnlockQuotaRepository` + `update`
- Produces: production repo using `SharedPreferencesAsync`, key `tankful.ads.quota.v1`

- [ ] **Step 1: Write test with SharedPreferencesAsync mock or in-memory**

Use `SharedPreferencesAsync` — in Flutter 3 tests, prefer injecting a fake prefs if the project pattern allows; otherwise test JSON round-trip via a thin codec:

```dart
// Prefer extracting:
class UnlockQuotaCodec {
  static Map<String, Object?> toJson(UnlockQuota q) => {
    'remaining': q.remaining,
    'initialized': q.initialized,
    'version': 1,
  };
  static UnlockQuota fromJson(Map<String, Object?> json) => UnlockQuota(
    remaining: json['remaining'] as int? ?? 0,
    initialized: json['initialized'] as bool? ?? false,
  );
}
```

Test codec + Memory already covers queue; prefs test: write/read through `PrefsUnlockQuotaRepository` with real `SharedPreferencesAsync` if available in widget/flutter test binding:

```dart
TestWidgetsFlutterBinding.ensureInitialized();
final repo = PrefsUnlockQuotaRepository();
await repo.update((_) => const UnlockQuota(remaining: 5, initialized: true));
expect((await repo.read()).remaining, 5);
```

- [ ] **Step 2: Implement PrefsUnlockQuotaRepository** with same `_serialized` queue as Memory, JSON in prefs key `tankful.ads.quota.v1`.

- [ ] **Step 3: Run test — PASS**

---

### Task 4: UnlockQuotaViewModel + RefuelGate (presentation, TDD)

**Files:**
- Create: `lib/presentation/ads/unlock_quota_view_model.dart`
- Create: `lib/presentation/ads/ads_scope.dart`
- Create: `lib/presentation/ads/refuel_gate.dart`
- Create: `lib/presentation/ads/unlock_sheet.dart`
- Create: `lib/data/ads/gateways/no_op_ads_gateway.dart`
- Create: `lib/data/ads/gateways/fake_banner_ads_port.dart`
- Test: `test/ads/unlock_quota_view_model_test.dart`
- Test: `test/ads/refuel_gate_test.dart`

**Interfaces:**
- Consumes: all use cases
- Produces: `UnlockQuotaViewModel`, `AdsScope`, `RefuelGate.start(BuildContext)`

- [ ] **Step 1: ViewModel API**

```dart
class UnlockQuotaViewModel extends ChangeNotifier {
  UnlockQuotaViewModel({
    required GetUnlockStatus getUnlockStatus,
    required EnsureCanStartRefuel ensureCanStartRefuel,
    required UnlockViaRewardedAd unlockViaRewardedAd,
    required AdsRemoteConfig config,
  });

  UnlockStatus? status;
  bool isShowingReward = false;
  String? lastError;

  Future<void> refresh();
  Future<StartRefuelDecision> requestStartRefuel();
  /// Shows ad; on earned refreshes status and returns true.
  Future<bool> watchAdToUnlock();
  bool get showBanner; // adsEnabled && bannerEnabled
}
```

Subscribe to `config.watch()` in constructor/`init` and call `refresh()`.

- [ ] **Step 2: ViewModel tests** — proceed vs needsReward; watchAd earned → true; dismissed → false; ads disabled → always proceed.

- [ ] **Step 3: Implement ViewModel + NoOp gateway** (`showRewardedUnlock` → `failed`) + FakeBannerAdsPort (`load` → failed/unavailable).

- [ ] **Step 4: Unlock sheet + RefuelGate**

```dart
// refuel_gate.dart — static helper
class RefuelGate {
  static Future<void> start(BuildContext context) async {
    final vm = AdsScope.of(context);
    final decision = await vm.requestStartRefuel();
    if (!context.mounted) return;
    if (decision == StartRefuelDecision.proceed) {
      await Navigator.of(context).pushNamed(RefuelScreen.route);
      return;
    }
    final earned = await showUnlockSheet(context, vm);
    if (!context.mounted) return;
    if (earned) {
      await Navigator.of(context).pushNamed(RefuelScreen.route);
    }
  }
}
```

`showUnlockSheet` returns `true` only if user completed reward. “Not now” → false.

Sheet copy:
- Title: `Unlock more fill-ups`
- Body: `Watch a short ad to unlock the next ${policy.nPerReward} logs.`
- Primary: `Watch ad`
- Secondary: `Not now`

- [ ] **Step 5: Widget test RefuelGate** with Fake gateway + pump MaterialApp routes; tap path that needs reward shows sheet; Not now does not push Refuel; Watch (fake earn) pushes Refuel.

- [ ] **Step 6: Run** `flutter test test/ads/` — PASS

---

### Task 5: Wire AppState consume + UI entry points + banners

**Files:**
- Modify: `lib/state/app_state.dart` — optional `ConsumeUnlockOnSave? onNewFillUpSaved` or inject use case
- Modify: `lib/app.dart` — AdsScope; gate `_openRefuel` and `openRefuelOnStart`
- Modify: `lib/main.dart` — composition: prefs repo, static config, fake/no-op gateway until keys
- Modify: `lib/ui/home_shell.dart` — `RefuelGate.start`
- Modify: `lib/ui/dashboard_screen.dart` — `BannerAdSlot` + keep `onLogFuel` as gated callback from shell
- Modify: `lib/ui/history_screen.dart` — `BannerAdSlot`
- Create: `lib/presentation/ads/banner_ad_slot.dart`
- Create: `lib/ads/ads_composition.dart`
- Modify: `test/app_state_test.dart` — assert consume called on create not update (inject recording callback)
- Test: `test/ads/banner_ad_slot_test.dart`

**AppState change (precise):**

```dart
/// Called after a successful insert of a fill-up that did not previously exist.
Future<void> Function()? onNewFillUpCreated;

Future<void> upsert(FillUp fillUp) async {
  final isNew = byId(fillUp.id) == null;
  // ... existing upsert body ...
  await _commit();
  if (isNew) await onNewFillUpCreated?.call();
}
```

In `main` / composition:

```dart
final ads = await AdsComposition.create(); // repo, config, gateway, use cases, vm
state.onNewFillUpCreated = () => ads.consumeUnlockOnSave(isNewFillUp: true);
```

**Cold start / widget:** In `TankfulApp`, do not use `initialRoute: RefuelScreen.route` when gated. Instead `openRefuelOnStart` → after first frame, `RefuelGate.start(context)` via a post-frame callback in a small bootstrap, **or** keep home as initial route and immediately gate. Spec: never skip the gate on widget deep link.

Replace:

```dart
initialRoute: widget.openRefuelOnStart ? RefuelScreen.route : null,
```

with always home initial, then:

```dart
if (widget.openRefuelOnStart) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = rootNavigatorKey.currentContext;
    if (ctx != null) RefuelGate.start(ctx);
  });
}
```

Same for `_openRefuel` from widget taps → `RefuelGate.start`.

**Edit fill-up** (`arguments: fillUp.id`) must **not** use RefuelGate — keep direct `pushNamed(..., arguments: id)`.

- [ ] **Step 1: AppState + test for isNew hook**
- [ ] **Step 2: AdsComposition + main/app wire AdsScope**
- [ ] **Step 3: HomeShell / widget paths / cold start gate**
- [ ] **Step 4: BannerAdSlot** — if `!vm.showBanner` return `SizedBox.shrink()`; else call `BannerAdsPort.load`; Fake port → empty placeholder sized box in debug optional; hide on failed
- [ ] **Step 5: Place slot in Dashboard + History scroll content**
- [ ] **Step 6: Run full suite** `flutter test` — PASS (existing 86 + new ads tests)

---

### Task 6: Integration stubs doc + AdMob/RC seam (keys last)

**Files:**
- Create: `docs/ADS_SETUP.md` — AdMob app IDs, unit IDs, Firebase RC keys table from spec, how to swap `StaticAdsRemoteConfig` → Firebase and `NoOp`/`Fake` → `AdMobAdsGateway`
- Create: `lib/data/ads/gateways/admob_ads_gateway.dart` — **skeleton** throwing `UnsupportedError('Wire AdMob unit IDs — see docs/ADS_SETUP.md')` OR behind `bool get isConfigured => false` falling back to Fake in debug
- Create: `lib/data/ads/config/firebase_ads_remote_config.dart` — skeleton same pattern
- Modify: `lib/ads/ads_composition.dart` — `useRealAds: false` flag default until keys present
- Modify: `pubspec.yaml` — **do not** add `google_mobile_ads` / Firebase until keys task; keep stubs without deps first. When user provides keys, add packages and implement.

For this task with keys deferred:

- [ ] **Step 1: Write `docs/ADS_SETUP.md`** with exact RC key names and composition swap steps
- [ ] **Step 2: Ensure debug build uses `FakeAdsGateway` (auto-earn) or a debug sheet that simulates Watch without AdMob**
- [ ] **Step 3: `flutter analyze` + `flutter test` clean
- [ ] **Step 4: Manual check list** — Android device + iOS sim: N free logs, sheet on N+1, Not now, Watch (fake), banner slot visible when enabled, kill switch via `StaticAdsRemoteConfig.setPolicy(adsEnabled: false)`

---

## Spec coverage checklist

| Spec item | Task |
|---|---|
| Soft lock + dismissible | 4, 5 |
| Rewarded unlock +N | 2, 4 |
| Consume on new save | 2, 5 |
| Banner Dashboard/History | 5 |
| Kill switch | 2, 4 |
| Ports / use cases / MVVM | 1–4 |
| Serialized quota writes | 2, 3 |
| Main-isolate ads + timeout | 2 (Fake), 6 (AdMob later) |
| Widget / cold start gate | 5 |
| Edit skips gate | 5 |
| Keys last | 6 |
| No IAP v1 | all |

## Placeholder / consistency self-review

- Fixed: banner via dedicated `BannerAdsPort` (not Flutter in domain)
- Fixed: `UnlockQuotaRepository.update` for atomic RMW
- Fixed: cold start must not bypass gate via `initialRoute`
- Types aligned: `StartRefuelDecision`, `RewardOutcome`, `AdsPolicy.defaults`
- Commits omitted per user rule (ask before committing)

---

## Execution handoff

Plan complete and saved to `docs/superpowers/plans/2026-12-15-ads-monetization.md`.

**Two execution options:**

1. **Subagent-Driven (recommended)** — fresh subagent per task, review between tasks  
2. **Inline Execution** — execute tasks in this session with checkpoints  

Which approach?
