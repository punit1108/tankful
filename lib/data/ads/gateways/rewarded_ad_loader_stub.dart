import 'package:tankful/data/ads/gateways/rewarded_ad_loader.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Used where the Mobile Ads SDK is not linked (web).
RewardedAdLoader createRewardedAdLoader() =>
    const UnavailableRewardedAdLoader();

class UnavailableRewardedAdLoader implements RewardedAdLoader {
  const UnavailableRewardedAdLoader();

  @override
  Future<void> initialize() async {}

  @override
  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  }) async {
    return RewardOutcome.failed;
  }
}
