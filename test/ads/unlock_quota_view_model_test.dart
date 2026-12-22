import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/config/static_ads_remote_config.dart';
import 'package:tankful/data/ads/gateways/fake_ads_gateway.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/usecases/ensure_can_start_refuel.dart';
import 'package:tankful/domain/ads/usecases/get_unlock_status.dart';
import 'package:tankful/domain/ads/usecases/unlock_via_rewarded_ad.dart';
import 'package:tankful/presentation/ads/unlock_quota_view_model.dart';

void main() {
  late MemoryUnlockQuotaRepository repo;
  late StaticAdsRemoteConfig config;
  late FakeAdsGateway gateway;
  UnlockQuotaViewModel? viewModel;

  setUp(() {
    repo = MemoryUnlockQuotaRepository();
    config = StaticAdsRemoteConfig();
    gateway = FakeAdsGateway();
  });

  tearDown(() {
    viewModel?.dispose();
    viewModel = null;
  });

  UnlockQuotaViewModel buildVm() {
    final created = UnlockQuotaViewModel(
      getUnlockStatus: GetUnlockStatus(repo: repo, config: config),
      ensureCanStartRefuel: EnsureCanStartRefuel(repo: repo, config: config),
      unlockViaRewardedAd: UnlockViaRewardedAd(
        repo: repo,
        config: config,
        gateway: gateway,
      ),
      config: config,
    );
    viewModel = created;
    return created;
  }

  test('refresh seeds the free quota and allows a fill-up', () async {
    final vm = buildVm();
    await vm.refresh();
    expect(vm.status?.remaining, 3);
    expect(vm.status?.canStartRefuel, isTrue);
    expect(vm.showBanner, isTrue);
  });

  test('requestStartRefuel needs a reward when the quota is empty', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final vm = buildVm();
    expect(
      await vm.requestStartRefuel(),
      StartRefuelDecision.needsReward,
    );
    expect(vm.status?.canStartRefuel, isFalse);
  });

  test('ads disabled always proceeds and hides the banner', () async {
    config.setPolicy(AdsPolicy.defaults.copyWith(adsEnabled: false));
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final vm = buildVm();
    expect(await vm.requestStartRefuel(), StartRefuelDecision.proceed);
    expect(vm.showBanner, isFalse);
  });

  test('banner_enabled false hides the banner without blocking refuel', () async {
    config.setPolicy(AdsPolicy.defaults.copyWith(bannerEnabled: false));
    final vm = buildVm();
    await vm.refresh();
    expect(vm.showBanner, isFalse);
    expect(await vm.requestStartRefuel(), StartRefuelDecision.proceed);
  });

  test('watchAdToUnlock grants quota only when the reward is earned', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final vm = buildVm();
    gateway.nextOutcome = RewardOutcome.earned;
    expect(await vm.watchAdToUnlock(), isTrue);
    expect(vm.status?.remaining, 3);
    expect(vm.lastError, isNull);
    expect(vm.isShowingReward, isFalse);

    gateway.nextOutcome = RewardOutcome.dismissed;
    expect(await vm.watchAdToUnlock(), isFalse);
    expect(vm.status?.remaining, 3);
    expect(vm.lastError, isNull);
  });

  test('a failed reward surfaces an error and does not grant', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final vm = buildVm();
    gateway.nextOutcome = RewardOutcome.failed;
    expect(await vm.watchAdToUnlock(), isFalse);
    expect(vm.lastError, 'Could not show the ad. Try again.');
    expect((await repo.read()).remaining, 0);
  });

  test('a timed out reward surfaces an error and does not grant', () async {
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    final vm = buildVm();
    gateway.nextOutcome = RewardOutcome.timedOut;
    expect(await vm.watchAdToUnlock(), isFalse);
    expect(vm.lastError, 'Could not show the ad. Try again.');
    expect((await repo.read()).remaining, 1);
  });
}
