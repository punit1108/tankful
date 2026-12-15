import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/config/ads_policy_mapper.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

void main() {
  test('missing keys use AdsPolicy.defaults', () {
    final policy = AdsPolicyMapper.fromRemoteMap(const {});

    expect(policy.adsEnabled, AdsPolicy.defaults.adsEnabled);
    expect(policy.bannerEnabled, AdsPolicy.defaults.bannerEnabled);
    expect(policy.nFree, AdsPolicy.defaults.nFree);
    expect(policy.nPerReward, AdsPolicy.defaults.nPerReward);
    expect(policy.rewardTimeout, AdsPolicy.defaults.rewardTimeout);
  });

  test('overrides replace only the keys that are present', () {
    final policy = AdsPolicyMapper.fromRemoteMap(const {
      'ads_enabled': false,
      'banner_enabled': false,
      'n_free': 1,
      'n_per_reward': 5,
      'reward_timeout_ms': 4000,
    });

    expect(policy.adsEnabled, isFalse);
    expect(policy.bannerEnabled, isFalse);
    expect(policy.nFree, 1);
    expect(policy.nPerReward, 5);
    expect(policy.rewardTimeout, const Duration(milliseconds: 4000));
    expect(policy.isUnlimited, isTrue);
  });

  test('string and numeric remote values coerce to the policy types', () {
    final policy = AdsPolicyMapper.fromRemoteMap(const {
      'ads_enabled': 'false',
      'banner_enabled': 0,
      'n_free': '2',
      'n_per_reward': 4.0,
      'reward_timeout_ms': '8000',
    });

    expect(policy.adsEnabled, isFalse);
    expect(policy.bannerEnabled, isFalse);
    expect(policy.nFree, 2);
    expect(policy.nPerReward, 4);
    expect(policy.rewardTimeout, const Duration(milliseconds: 8000));
  });

  test('invalid numbers and non-positive timeout fall back to defaults', () {
    final policy = AdsPolicyMapper.fromRemote(
      nFree: -1,
      nPerReward: null,
      rewardTimeoutMs: 0,
    );

    expect(policy.nFree, AdsPolicy.defaults.nFree);
    expect(policy.nPerReward, AdsPolicy.defaults.nPerReward);
    expect(policy.rewardTimeout, AdsPolicy.defaults.rewardTimeout);
  });

  test('remoteDefaults match AdsPolicy.defaults', () {
    expect(AdsPolicyMapper.remoteDefaults, {
      'ads_enabled': true,
      'banner_enabled': true,
      'n_free': 3,
      'n_per_reward': 3,
      'reward_timeout_ms': 15000,
    });
  });
}
