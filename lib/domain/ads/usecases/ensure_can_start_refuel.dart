import '../config/ads_remote_config.dart';
import '../entities/ads_entities.dart';
import '../repositories/unlock_quota_repository.dart';
import 'get_unlock_status.dart';

class EnsureCanStartRefuel {
  EnsureCanStartRefuel({required this.repo, required this.config});

  final UnlockQuotaRepository repo;
  final AdsRemoteConfig config;

  Future<StartRefuelDecision> call() async {
    final status = await GetUnlockStatus(repo: repo, config: config)();
    return status.canStartRefuel
        ? StartRefuelDecision.proceed
        : StartRefuelDecision.needsReward;
  }
}
