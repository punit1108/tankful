import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/ads_gateway.dart';

/// Gateway used when ads are not wired up. Rewarded unlock always fails so
/// callers do not grant quota.
class NoOpAdsGateway implements AdsGateway {
  @override
  Future<void> initialize() async {}

  @override
  Future<RewardOutcome> showRewardedUnlock({required Duration timeout}) async {
    return RewardOutcome.failed;
  }
}
