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
