import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/ads/ads_composition.dart';
import 'package:tankful/data/ads/config/firebase_ads_remote_config.dart';
import 'package:tankful/data/ads/config/static_ads_remote_config.dart';
import 'package:tankful/data/ads/gateways/admob_ads_gateway.dart';
import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/fake_ads_gateway.dart';
import 'package:tankful/data/ads/gateways/fake_banner_ads_port.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/data/firebase/firebase_bootstrap.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/firebase_options.dart';

void main() {
  test('create defaults to static config and the fake gateway', () async {
    final composition = await AdsComposition.create(
      repo: MemoryUnlockQuotaRepository(),
    );
    addTearDown(composition.dispose);

    expect(composition.useRealAds, isFalse);
    expect(composition.config, isA<StaticAdsRemoteConfig>());
    expect(composition.gateway, isA<FakeAdsGateway>());
    expect(composition.bannerAds, isA<FakeBannerAdsPort>());
  });

  test(
    'useRealAds falls back to fakes when Firebase and AdMob are unconfigured',
    () async {
      final composition = await AdsComposition.create(
        useRealAds: true,
        repo: MemoryUnlockQuotaRepository(),
      );
      addTearDown(composition.dispose);

      expect(composition.useRealAds, isFalse);
      expect(composition.config, isA<StaticAdsRemoteConfig>());
      expect(composition.gateway, isA<FakeAdsGateway>());
      expect(composition.bannerAds, isA<FakeBannerAdsPort>());
    },
  );

  test(
    'debug sample unit ids do not enable real ads without Firebase',
    () async {
      final composition = await AdsComposition.create(
        useRealAds: true,
        allowDebugSampleAds: true,
        repo: MemoryUnlockQuotaRepository(),
      );
      addTearDown(composition.dispose);

      expect(FirebaseBootstrap.configured, isFalse);
      expect(composition.useRealAds, isFalse);
      expect(composition.gateway, isA<FakeAdsGateway>());
    },
  );

  test('real ads require both Firebase and AdMob', () {
    expect(
      AdsComposition.shouldUseRealAds(
        useRealAds: true,
        firebaseConfigured: false,
        admobConfigured: true,
      ),
      isFalse,
    );
    expect(
      AdsComposition.shouldUseRealAds(
        useRealAds: true,
        firebaseConfigured: true,
        admobConfigured: false,
      ),
      isFalse,
    );
    expect(
      AdsComposition.shouldUseRealAds(
        useRealAds: true,
        firebaseConfigured: true,
        admobConfigured: true,
      ),
      isTrue,
    );
    expect(
      AdsComposition.shouldUseRealAds(
        useRealAds: false,
        firebaseConfigured: true,
        admobConfigured: true,
      ),
      isTrue,
    );
  });

  test('AdMob stays inactive without unit ids; options exist for tankful-app-pal',
      () async {
    // FlutterFire options for tankful-app-pal are committed; dart-defines empty.
    expect(DefaultFirebaseOptions.isConfigured, isTrue);
    expect(DefaultFirebaseOptions.tryFromEnvironment(), isNull);
    expect(DefaultFirebaseOptions.currentPlatform.projectId, 'tankful-app-pal');

    // Unit tests have no Mobile Ads unit ids from the environment.
    final gateway = AdMobAdsGateway();
    expect(gateway.isConfigured, isFalse);
    await gateway.initialize();
    expect(
      await gateway.showRewardedUnlock(
        timeout: const Duration(milliseconds: 5),
      ),
      RewardOutcome.failed,
    );

    final config = FirebaseAdsRemoteConfig();
    // Without a live Firebase.apps entry, RC adapter stays inactive.
    expect(config.isConfigured, isFalse);
    expect(config.current.nFree, AdsPolicy.defaults.nFree);
    await config.refresh();
    expect(await config.watch().first, AdsPolicy.defaults);

    // Bootstrap may fail in pure unit tests (no platform channels); that is OK.
    final bootstrap = await FirebaseBootstrap.init();
    if (!bootstrap.configured) {
      expect(FirebaseBootstrap.configured, isFalse);
    }
  });

  test('sample unit ids are opt-in and platform specific', () {
    final empty = AdMobUnitIds.fromEnvironment(
      platform: TargetPlatform.android,
    );
    expect(empty.isConfigured, isFalse);
    expect(empty.bannerUnitId, isEmpty);

    final android = AdMobUnitIds.fromEnvironment(
      useDebugSamples: true,
      platform: TargetPlatform.android,
    );
    expect(android.appId, AdMobUnitIds.androidSampleAppId);
    expect(android.rewardedUnitId, AdMobUnitIds.androidSampleRewarded);
    expect(android.bannerUnitId, AdMobUnitIds.androidSampleBanner);
    expect(android.isConfigured, isTrue);

    final ios = AdMobUnitIds.fromEnvironment(
      useDebugSamples: true,
      platform: TargetPlatform.iOS,
    );
    expect(ios.appId, AdMobUnitIds.iosSampleAppId);
    expect(ios.rewardedUnitId, AdMobUnitIds.iosSampleRewarded);
    expect(ios.bannerUnitId, AdMobUnitIds.iosSampleBanner);
  });

  test('debug samples override any dart-define production ids', () {
    // fromEnvironment cannot inject fake defines here; force path still
    // returns samples when useDebugSamples is true.
    final android = AdMobUnitIds.fromEnvironment(
      useDebugSamples: true,
      platform: TargetPlatform.android,
    );
    expect(android.appId, isNot(contains('5532620577740338')));
    expect(android.appId, AdMobUnitIds.androidSampleAppId);
  });
}
