import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

void main() {
  test('AdsPolicy.defaults match spec', () {
    expect(AdsPolicy.defaults.nFree, 3);
    expect(AdsPolicy.defaults.nPerReward, 3);
    expect(AdsPolicy.defaults.isUnlimited, isFalse);
    expect(AdsPolicy.defaults.adsEnabled, isTrue);
    expect(AdsPolicy.defaults.bannerEnabled, isTrue);
    expect(
      AdsPolicy.defaults.rewardTimeout,
      const Duration(milliseconds: 15000),
    );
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

  test('AdsPolicy.copyWith overrides only given fields', () {
    final updated = AdsPolicy.defaults.copyWith(adsEnabled: false, nFree: 1);
    expect(updated.isUnlimited, isTrue);
    expect(updated.nFree, 1);
    expect(updated.nPerReward, AdsPolicy.defaults.nPerReward);
    expect(updated.bannerEnabled, AdsPolicy.defaults.bannerEnabled);
    expect(updated.rewardTimeout, AdsPolicy.defaults.rewardTimeout);
  });
}
