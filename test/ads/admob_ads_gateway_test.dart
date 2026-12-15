import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/ads/gateways/admob_ads_gateway.dart';
import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/rewarded_ad_loader.dart';
import 'package:tankful/data/ads/gateways/rewarded_show_session.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

const _ids = AdMobUnitIds(
  appId: 'ca-app-pub-3940256099942544~3347511713',
  rewardedUnitId: 'ca-app-pub-3940256099942544/5224354917',
  bannerUnitId: 'ca-app-pub-3940256099942544/6300978111',
);

void main() {
  test('dismiss without a reward is dismissed', () {
    final session = RewardedShowSession();
    expect(session.dismiss(), RewardOutcome.dismissed);
    expect(session.timeOut(), RewardOutcome.dismissed);
  });

  test('a reward earned before dismiss or timeout stays earned', () {
    final session = RewardedShowSession()..markEarned();
    expect(session.dismiss(), RewardOutcome.earned);

    final timedOut = RewardedShowSession()..markEarned();
    expect(timedOut.timeOut(), RewardOutcome.earned);
  });

  test('fail and timeout are terminal', () {
    expect(RewardedShowSession().fail(), RewardOutcome.failed);
    expect(RewardedShowSession().timeOut(), RewardOutcome.timedOut);
  });

  test('configured gateway returns the loader outcome', () async {
    final loader = _ScriptedLoader(RewardOutcome.earned);
    final gateway = AdMobAdsGateway(ids: _ids, loader: loader);

    expect(gateway.isConfigured, isTrue);
    await gateway.initialize();
    final outcome = await gateway.showRewardedUnlock(
      timeout: const Duration(seconds: 1),
    );

    expect(loader.inits, 1);
    expect(loader.shows, 1);
    expect(loader.lastUnitId, _ids.rewardedUnitId);
    expect(outcome, RewardOutcome.earned);
  });

  test('a hung loader times out', () async {
    final gateway = AdMobAdsGateway(ids: _ids, loader: const _HungLoader());

    final outcome = await gateway.showRewardedUnlock(
      timeout: const Duration(milliseconds: 10),
    );

    expect(outcome, RewardOutcome.timedOut);
  });

  test('loader errors become a failed reward', () async {
    final gateway = AdMobAdsGateway(ids: _ids, loader: const _ThrowingLoader());

    expect(
      await gateway.showRewardedUnlock(timeout: const Duration(seconds: 1)),
      RewardOutcome.failed,
    );
  });

  test('unconfigured gateway does not call the loader', () async {
    final loader = _ScriptedLoader(RewardOutcome.earned);
    final gateway = AdMobAdsGateway(
      ids: const AdMobUnitIds(appId: '', rewardedUnitId: '', bannerUnitId: ''),
      loader: loader,
    );

    await gateway.initialize();
    final outcome = await gateway.showRewardedUnlock(
      timeout: const Duration(seconds: 1),
    );

    expect(gateway.isConfigured, isFalse);
    expect(loader.inits, 0);
    expect(loader.shows, 0);
    expect(outcome, RewardOutcome.failed);
  });
}

class _ScriptedLoader implements RewardedAdLoader {
  _ScriptedLoader(this.outcome);

  final RewardOutcome outcome;
  int inits = 0;
  int shows = 0;
  String? lastUnitId;

  @override
  Future<void> initialize() async {
    inits++;
  }

  @override
  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  }) async {
    shows++;
    lastUnitId = unitId;
    return outcome;
  }
}

class _HungLoader implements RewardedAdLoader {
  const _HungLoader();

  @override
  Future<void> initialize() async {}

  @override
  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  }) {
    return Completer<RewardOutcome>().future;
  }
}

class _ThrowingLoader implements RewardedAdLoader {
  const _ThrowingLoader();

  @override
  Future<void> initialize() async {}

  @override
  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  }) {
    throw StateError('no fill');
  }
}
