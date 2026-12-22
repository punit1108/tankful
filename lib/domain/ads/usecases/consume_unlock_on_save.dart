import '../config/ads_remote_config.dart';
import '../repositories/unlock_quota_repository.dart';

class ConsumeUnlockOnSave {
  ConsumeUnlockOnSave({required this.repo, required this.config});

  final UnlockQuotaRepository repo;
  final AdsRemoteConfig config;

  Future<void> call({required bool isNewFillUp}) async {
    if (!isNewFillUp || config.current.isUnlimited) return;

    await repo.update((current) {
      final next = current.remaining - 1;
      return current.copyWith(remaining: next < 0 ? 0 : next);
    });
  }
}
