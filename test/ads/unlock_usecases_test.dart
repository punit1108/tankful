import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/config/static_ads_remote_config.dart';
import 'package:tankful/data/ads/gateways/fake_ads_gateway.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/usecases/consume_unlock_on_save.dart';
import 'package:tankful/domain/ads/usecases/ensure_can_start_refuel.dart';
import 'package:tankful/domain/ads/usecases/get_unlock_status.dart';
import 'package:tankful/domain/ads/usecases/unlock_via_rewarded_ad.dart';

void main() {
  late MemoryUnlockQuotaRepository repo;
  late StaticAdsRemoteConfig config;
  late FakeAdsGateway gateway;

  setUp(() {
    repo = MemoryUnlockQuotaRepository();
    config = StaticAdsRemoteConfig();
    gateway = FakeAdsGateway();
  });

  test('first GetUnlockStatus seeds nFree', () async {
    final status = await GetUnlockStatus(repo: repo, config: config)();
    expect(status.remaining, 3);
    expect(status.canStartRefuel, isTrue);
    expect((await repo.read()).initialized, isTrue);
  });

  test('EnsureCanStartRefuel needsReward at 0', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final decision = await EnsureCanStartRefuel(repo: repo, config: config)();
    expect(decision, StartRefuelDecision.needsReward);
  });

  test('EnsureCanStartRefuel proceed when ads disabled', () async {
    config = StaticAdsRemoteConfig(
      AdsPolicy.defaults.copyWith(adsEnabled: false),
    );
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final decision = await EnsureCanStartRefuel(repo: repo, config: config)();
    expect(decision, StartRefuelDecision.proceed);
  });

  test('UnlockViaRewardedAd grants nPerReward on earned', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    gateway.nextOutcome = RewardOutcome.earned;
    final outcome = await UnlockViaRewardedAd(
      repo: repo,
      config: config,
      gateway: gateway,
    )();
    expect(outcome, RewardOutcome.earned);
    expect((await repo.read()).remaining, 3);
  });

  test('UnlockViaRewardedAd grant survives a later seed', () async {
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    gateway.nextOutcome = RewardOutcome.earned;
    await UnlockViaRewardedAd(repo: repo, config: config, gateway: gateway)();
    final status = await GetUnlockStatus(repo: repo, config: config)();
    expect(status.remaining, 4);
    expect((await repo.read()).initialized, isTrue);
  });

  test('UnlockViaRewardedAd does not grant on dismissed', () async {
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    gateway.nextOutcome = RewardOutcome.dismissed;
    final outcome = await UnlockViaRewardedAd(
      repo: repo,
      config: config,
      gateway: gateway,
    )();
    expect(outcome, RewardOutcome.dismissed);
    expect((await repo.read()).remaining, 0);
  });

  test('ConsumeUnlockOnSave decrements on create only when ads on', () async {
    await repo.write(const UnlockQuota(remaining: 2, initialized: true));
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true);
    expect((await repo.read()).remaining, 1);
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: false);
    expect((await repo.read()).remaining, 1);
  });

  test('ConsumeUnlockOnSave no-op when unlimited', () async {
    config = StaticAdsRemoteConfig(
      AdsPolicy.defaults.copyWith(adsEnabled: false),
    );
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    await ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true);
    expect((await repo.read()).remaining, 1);
  });

  test('concurrent consume/grant does not corrupt remaining', () async {
    await repo.write(const UnlockQuota(remaining: 1, initialized: true));
    gateway.nextOutcome = RewardOutcome.earned;
    await Future.wait([
      ConsumeUnlockOnSave(repo: repo, config: config)(isNewFillUp: true),
      UnlockViaRewardedAd(repo: repo, config: config, gateway: gateway)(),
    ]);
    expect((await repo.read()).remaining, 3);
  });
}
