import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/rewarded_ad_loader.dart';

import 'rewarded_ad_loader_stub.dart'
    if (dart.library.io) 'rewarded_ad_loader_io.dart';

import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/ads_gateway.dart';

/// Rewarded unlocks via AdMob.
///
/// [isConfigured] is true when the app id and rewarded unit id are
/// non-empty. Unconfigured calls fail soft: [initialize] returns and
/// [showRewardedUnlock] resolves to [RewardOutcome.failed].
class AdMobAdsGateway implements AdsGateway {
  AdMobAdsGateway({AdMobUnitIds? ids, RewardedAdLoader? loader})
    : _ids = ids ?? AdMobUnitIds.fromEnvironment(),
      _loader = loader ?? createRewardedAdLoader();

  static const unconfiguredMessage =
      'Wire AdMob unit IDs — see docs/FIREBASE_SETUP.md';

  final AdMobUnitIds _ids;
  final RewardedAdLoader _loader;

  AdMobUnitIds get ids => _ids;

  bool get isConfigured => _ids.isConfigured;

  @override
  Future<void> initialize() async {
    if (!isConfigured) return;
    try {
      await _loader.initialize();
    } catch (_) {}
  }

  @override
  Future<RewardOutcome> showRewardedUnlock({required Duration timeout}) async {
    if (!isConfigured) return RewardOutcome.failed;
    try {
      return await _loader
          .showRewarded(unitId: _ids.rewardedUnitId, timeout: timeout)
          .timeout(timeout, onTimeout: () => RewardOutcome.timedOut);
    } catch (_) {
      return RewardOutcome.failed;
    }
  }
}
