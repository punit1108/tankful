import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Maps Firebase Remote Config values onto [AdsPolicy].
///
/// Missing or unusable values stay on [AdsPolicy.defaults]. The mapper is
/// pure so unit tests do not need a Firebase app.
class AdsPolicyMapper {
  const AdsPolicyMapper._();

  static const adsEnabledKey = 'ads_enabled';
  static const bannerEnabledKey = 'banner_enabled';
  static const nFreeKey = 'n_free';
  static const nPerRewardKey = 'n_per_reward';
  static const rewardTimeoutMsKey = 'reward_timeout_ms';

  /// Defaults passed to `FirebaseRemoteConfig.setDefaults`.
  static Map<String, dynamic> get remoteDefaults => {
    adsEnabledKey: AdsPolicy.defaults.adsEnabled,
    bannerEnabledKey: AdsPolicy.defaults.bannerEnabled,
    nFreeKey: AdsPolicy.defaults.nFree,
    nPerRewardKey: AdsPolicy.defaults.nPerReward,
    rewardTimeoutMsKey: AdsPolicy.defaults.rewardTimeout.inMilliseconds,
  };

  static AdsPolicy fromRemote({
    bool? adsEnabled,
    bool? bannerEnabled,
    int? nFree,
    int? nPerReward,
    int? rewardTimeoutMs,
  }) {
    final defaults = AdsPolicy.defaults;
    final timeoutMs = rewardTimeoutMs;
    return AdsPolicy(
      adsEnabled: adsEnabled ?? defaults.adsEnabled,
      bannerEnabled: bannerEnabled ?? defaults.bannerEnabled,
      nFree: nFree == null || nFree < 0 ? defaults.nFree : nFree,
      nPerReward: nPerReward == null || nPerReward < 0
          ? defaults.nPerReward
          : nPerReward,
      rewardTimeout: timeoutMs == null || timeoutMs <= 0
          ? defaults.rewardTimeout
          : Duration(milliseconds: timeoutMs),
    );
  }

  static AdsPolicy fromRemoteMap(Map<String, Object?> values) {
    return fromRemote(
      adsEnabled: _asBool(values[adsEnabledKey]),
      bannerEnabled: _asBool(values[bannerEnabledKey]),
      nFree: _asInt(values[nFreeKey]),
      nPerReward: _asInt(values[nPerRewardKey]),
      rewardTimeoutMs: _asInt(values[rewardTimeoutMsKey]),
    );
  }

  static bool? _asBool(Object? value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is num) {
      if (value == 1) return true;
      if (value == 0) return false;
      return null;
    }
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case '1':
          return true;
        case 'false':
        case '0':
          return false;
      }
    }
    return null;
  }

  static int? _asInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
