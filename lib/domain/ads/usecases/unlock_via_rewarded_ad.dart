import '../config/ads_remote_config.dart';
import '../entities/ads_entities.dart';
import '../gateways/ads_gateway.dart';
import '../repositories/unlock_quota_repository.dart';

class UnlockViaRewardedAd {
  UnlockViaRewardedAd({
    required this.repo,
    required this.config,
    required this.gateway,
  });

  final UnlockQuotaRepository repo;
  final AdsRemoteConfig config;
  final AdsGateway gateway;

  Future<RewardOutcome> call() async {
    final policy = config.current;
    if (policy.isUnlimited) return RewardOutcome.earned;

    final outcome = await gateway.showRewardedUnlock(
      timeout: policy.rewardTimeout,
    );
    if (outcome != RewardOutcome.earned) return outcome;

    await repo.update(
      (current) => current.copyWith(
        remaining: current.remaining + policy.nPerReward,
        initialized: true,
      ),
    );
    return outcome;
  }
}
