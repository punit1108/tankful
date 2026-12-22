import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/ads/config/firebase_ads_remote_config.dart';
import '../data/ads/config/static_ads_remote_config.dart';
import '../data/ads/gateways/admob_ads_gateway.dart';
import '../data/ads/gateways/admob_banner_ads_port.dart';
import '../data/ads/gateways/admob_unit_ids.dart';
import '../data/ads/gateways/fake_ads_gateway.dart';
import '../data/ads/gateways/fake_banner_ads_port.dart';
import '../data/ads/repositories/memory_unlock_quota_repository.dart';
import '../data/ads/repositories/prefs_unlock_quota_repository.dart';
import '../data/firebase/firebase_bootstrap.dart';
import '../domain/ads/config/ads_remote_config.dart';
import '../domain/ads/gateways/ads_gateway.dart';
import '../domain/ads/gateways/banner_ads_port.dart';
import '../domain/ads/repositories/unlock_quota_repository.dart';
import '../domain/ads/usecases/consume_unlock_on_save.dart';
import '../domain/ads/usecases/ensure_can_start_refuel.dart';
import '../domain/ads/usecases/get_unlock_status.dart';
import '../domain/ads/usecases/unlock_via_rewarded_ad.dart';
import '../presentation/ads/unlock_quota_view_model.dart';

/// Wires the ads graph: quota repo, policy, gateways, use cases, and the
/// view model the widget tree reads.
///
/// Rewarded and banner traffic uses fakes until Firebase and AdMob are
/// both configured. An unconfigured [create] call falls back silently.
/// See `docs/FIREBASE_SETUP.md`.
class AdsComposition {
  AdsComposition._({
    required this.useRealAds,
    required this.config,
    required this.gateway,
    required this.bannerAds,
    required this.viewModel,
    required this._consumeOnSave,
  });

  /// True only when this graph is using Firebase Remote Config and AdMob.
  final bool useRealAds;
  final AdsRemoteConfig config;
  final AdsGateway gateway;
  final BannerAdsPort bannerAds;
  final UnlockQuotaViewModel viewModel;
  final ConsumeUnlockOnSave _consumeOnSave;

  /// Reads the on-device quota and the policy, then builds the graph.
  /// Remote-config network refresh is not awaited.
  ///
  /// Real Remote Config and AdMob are selected when Firebase has started
  /// and AdMob unit ids are present. Otherwise the graph stays on
  /// [StaticAdsRemoteConfig], [FakeAdsGateway], and [FakeBannerAdsPort].
  /// [useRealAds] records that the caller asked for the real stack; it does
  /// not throw when the project files are missing.
  ///
  /// [allowDebugSampleAds] fills Google's sample unit ids when the
  /// dart-defines are empty. [main] passes this only for debug builds.
  static Future<AdsComposition> create({
    bool useRealAds = false,
    bool allowDebugSampleAds = false,
    UnlockQuotaRepository? repo,
    AdsRemoteConfig? config,
    AdsGateway? gateway,
    BannerAdsPort? bannerAds,
  }) async {
    final ids = AdMobUnitIds.fromEnvironment(
      useDebugSamples: allowDebugSampleAds && !kIsWeb,
    );
    final firebaseConfigured = config is FirebaseAdsRemoteConfig
        ? config.isConfigured
        : config == null && FirebaseBootstrap.configured;
    final admobConfigured =
        !kIsWeb &&
        (gateway is AdMobAdsGateway
            ? gateway.isConfigured
            : gateway == null && ids.isConfigured);
    final real = shouldUseRealAds(
      useRealAds: useRealAds,
      firebaseConfigured: firebaseConfigured,
      admobConfigured: admobConfigured,
    );

    final AdsRemoteConfig resolvedConfig;
    final AdsGateway resolvedGateway;
    final BannerAdsPort resolvedBanner;
    if (real) {
      resolvedConfig = config ?? FirebaseAdsRemoteConfig();
      resolvedGateway = gateway ?? AdMobAdsGateway(ids: ids);
      resolvedBanner = bannerAds ?? AdMobBannerAdsPort(ids: ids);
    } else {
      resolvedConfig = _usableConfig(config);
      resolvedGateway = _usableGateway(gateway);
      resolvedBanner = _usableBanner(bannerAds);
    }

    await resolvedGateway.initialize();
    unawaited(resolvedConfig.refresh());
    final composition = _assemble(
      useRealAds: real,
      repo: repo ?? PrefsUnlockQuotaRepository(),
      config: resolvedConfig,
      gateway: resolvedGateway,
      bannerAds: resolvedBanner,
    );
    await composition.viewModel.refresh();
    return composition;
  }

  /// Real adapters run only when both backends are configured.
  ///
  /// [useRealAds] is the caller's request. An unconfigured request falls
  /// back. When Firebase is already up and unit ids are present, the real
  /// stack is used even if the flag was left false.
  static bool shouldUseRealAds({
    required bool useRealAds,
    required bool firebaseConfigured,
    required bool admobConfigured,
  }) {
    if (!firebaseConfigured || !admobConfigured) return false;
    return useRealAds || firebaseConfigured;
  }

  /// In-memory fakes for widget tests and previews that do not call [create].
  factory AdsComposition.memory({
    UnlockQuotaRepository? repo,
    AdsRemoteConfig? config,
    AdsGateway? gateway,
    BannerAdsPort? bannerAds,
  }) {
    return _assemble(
      useRealAds: false,
      repo: repo ?? MemoryUnlockQuotaRepository(),
      config: config ?? StaticAdsRemoteConfig(),
      gateway: gateway ?? FakeAdsGateway(),
      bannerAds: bannerAds ?? FakeBannerAdsPort(),
    );
  }

  static AdsRemoteConfig _usableConfig(AdsRemoteConfig? config) {
    if (config == null) return StaticAdsRemoteConfig();
    if (config is FirebaseAdsRemoteConfig && !config.isConfigured) {
      return StaticAdsRemoteConfig();
    }
    return config;
  }

  static AdsGateway _usableGateway(AdsGateway? gateway) {
    if (gateway == null) return FakeAdsGateway();
    if (gateway is AdMobAdsGateway && !gateway.isConfigured) {
      return FakeAdsGateway();
    }
    return gateway;
  }

  static BannerAdsPort _usableBanner(BannerAdsPort? bannerAds) {
    if (bannerAds == null) return FakeBannerAdsPort();
    if (bannerAds is AdMobBannerAdsPort && !bannerAds.isConfigured) {
      return FakeBannerAdsPort();
    }
    return bannerAds;
  }

  static AdsComposition _assemble({
    required bool useRealAds,
    required UnlockQuotaRepository repo,
    required AdsRemoteConfig config,
    required AdsGateway gateway,
    required BannerAdsPort bannerAds,
  }) {
    return AdsComposition._(
      useRealAds: useRealAds,
      config: config,
      gateway: gateway,
      bannerAds: bannerAds,
      viewModel: UnlockQuotaViewModel(
        getUnlockStatus: GetUnlockStatus(repo: repo, config: config),
        ensureCanStartRefuel: EnsureCanStartRefuel(repo: repo, config: config),
        unlockViaRewardedAd: UnlockViaRewardedAd(
          repo: repo,
          config: config,
          gateway: gateway,
        ),
        config: config,
      ),
      consumeOnSave: ConsumeUnlockOnSave(repo: repo, config: config),
    );
  }

  /// Decrements quota for a new fill-up, then refreshes what the UI is showing.
  Future<void> consumeUnlockOnSave({required bool isNewFillUp}) async {
    await _consumeOnSave(isNewFillUp: isNewFillUp);
    await viewModel.refresh();
  }

  void dispose() {
    viewModel.dispose();
    bannerAds.dispose();
  }
}
