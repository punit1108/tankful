import 'package:flutter/foundation.dart';

/// AdMob application and unit ids from `--dart-define`.
///
/// Empty strings mean "not configured". Google's published sample ids are
/// applied only when the caller passes [AdMobUnitIds.fromEnvironment]
/// `useDebugSamples: true` (debug composition). They are not the default
/// for release or for a plain [AdMobUnitIds.fromEnvironment] call.
class AdMobUnitIds {
  const AdMobUnitIds({
    required this.appId,
    required this.rewardedUnitId,
    required this.bannerUnitId,
  });

  /// Google's Android sample app id. Manifest fallback only — not a
  /// production app id. See `docs/FIREBASE_SETUP.md`.
  static const androidSampleAppId = 'ca-app-pub-3940256099942544~3347511713';

  /// Google's iOS sample app id.
  static const iosSampleAppId = 'ca-app-pub-3940256099942544~1458002511';

  /// Google's Android sample rewarded unit.
  static const androidSampleRewarded = 'ca-app-pub-3940256099942544/5224354917';

  /// Google's iOS sample rewarded unit.
  static const iosSampleRewarded = 'ca-app-pub-3940256099942544/1712485313';

  /// Google's Android sample banner unit.
  static const androidSampleBanner = 'ca-app-pub-3940256099942544/6300978111';

  /// Google's iOS sample banner unit.
  static const iosSampleBanner = 'ca-app-pub-3940256099942544/2934735716';

  static const appIdAndroidEnv = String.fromEnvironment(
    'TANKFUL_ADMOB_APP_ID_ANDROID',
  );
  static const appIdIosEnv = String.fromEnvironment('TANKFUL_ADMOB_APP_ID_IOS');
  static const rewardedAndroidEnv = String.fromEnvironment(
    'TANKFUL_ADMOB_REWARDED_ANDROID',
  );
  static const rewardedIosEnv = String.fromEnvironment(
    'TANKFUL_ADMOB_REWARDED_IOS',
  );
  static const bannerAndroidEnv = String.fromEnvironment(
    'TANKFUL_ADMOB_BANNER_ANDROID',
  );
  static const bannerIosEnv = String.fromEnvironment(
    'TANKFUL_ADMOB_BANNER_IOS',
  );

  final String appId;
  final String rewardedUnitId;
  final String bannerUnitId;

  /// Rewarded traffic needs an app id and a rewarded unit. Banners are
  /// optional and collapse when [bannerUnitId] is empty.
  bool get isConfigured => appId.isNotEmpty && rewardedUnitId.isNotEmpty;

  factory AdMobUnitIds.fromEnvironment({
    bool useDebugSamples = false,
    TargetPlatform? platform,
  }) {
    final resolved = platform ?? defaultTargetPlatform;
    final ios =
        resolved == TargetPlatform.iOS || resolved == TargetPlatform.macOS;
    var appId = ios ? appIdIosEnv : appIdAndroidEnv;
    var rewarded = ios ? rewardedIosEnv : rewardedAndroidEnv;
    var banner = ios ? bannerIosEnv : bannerAndroidEnv;
    // Debug composition always uses Google's sample inventory so dogfooding
    // with ads_config.json cannot generate invalid live-ad traffic.
    if (useDebugSamples) {
      appId = ios ? iosSampleAppId : androidSampleAppId;
      rewarded = ios ? iosSampleRewarded : androidSampleRewarded;
      banner = ios ? iosSampleBanner : androidSampleBanner;
    }
    return AdMobUnitIds(
      appId: appId,
      rewardedUnitId: rewarded,
      bannerUnitId: banner,
    );
  }
}
