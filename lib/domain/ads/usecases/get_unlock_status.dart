import '../config/ads_remote_config.dart';
import '../entities/ads_entities.dart';
import '../repositories/unlock_quota_repository.dart';

class GetUnlockStatus {
  GetUnlockStatus({required this.repo, required this.config});

  final UnlockQuotaRepository repo;
  final AdsRemoteConfig config;

  Future<UnlockStatus> call() async {
    final policy = config.current;
    if (policy.isUnlimited) {
      final stored = await repo.read();
      return UnlockStatus(
        canStartRefuel: true,
        remaining: stored.remaining,
        policy: policy,
      );
    }

    final quota = await repo.update((current) {
      if (current.initialized) return current;
      return UnlockQuota(remaining: policy.nFree, initialized: true);
    });

    return UnlockStatus(
      canStartRefuel: quota.remaining > 0,
      remaining: quota.remaining,
      policy: policy,
    );
  }
}
