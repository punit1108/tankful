import '../entities/ads_entities.dart';

abstract interface class AdsGateway {
  Future<void> initialize();
  Future<RewardOutcome> showRewardedUnlock({required Duration timeout});
}
