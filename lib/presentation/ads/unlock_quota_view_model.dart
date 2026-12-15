import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/firebase/tankful_telemetry.dart';
import '../../domain/ads/config/ads_remote_config.dart';
import '../../domain/ads/entities/ads_entities.dart';
import '../../domain/ads/usecases/ensure_can_start_refuel.dart';
import '../../domain/ads/usecases/get_unlock_status.dart';
import '../../domain/ads/usecases/unlock_via_rewarded_ad.dart';

class UnlockQuotaViewModel extends ChangeNotifier {
  UnlockQuotaViewModel({
    required this.getUnlockStatus,
    required this.ensureCanStartRefuel,
    required this.unlockViaRewardedAd,
    required this.config,
  }) {
    _subscription = config.watch().listen((_) {
      unawaited(refresh());
    });
  }

  final GetUnlockStatus getUnlockStatus;
  final EnsureCanStartRefuel ensureCanStartRefuel;
  final UnlockViaRewardedAd unlockViaRewardedAd;
  final AdsRemoteConfig config;
  late final StreamSubscription<AdsPolicy> _subscription;
  var _disposed = false;

  UnlockStatus? status;
  bool isShowingReward = false;
  String? lastError;

  /// Banner inventory is shown only when both switches in remote config are on.
  bool get showBanner =>
      config.current.adsEnabled && config.current.bannerEnabled;

  Future<void> refresh() async {
    final next = await getUnlockStatus();
    if (_disposed) return;
    status = next;
    _notify();
  }

  Future<StartRefuelDecision> requestStartRefuel() async {
    final decision = await ensureCanStartRefuel();
    if (decision == StartRefuelDecision.needsReward) {
      unawaited(
        TankfulTelemetry.adsGateShown(platform: defaultTargetPlatform.name),
      );
    }
    await refresh();
    return decision;
  }

  /// Shows a rewarded ad. Returns true only when the reward is earned, and
  /// refreshes [status] either way so the sheet and callers see the new quota.
  Future<bool> watchAdToUnlock() async {
    isShowingReward = true;
    lastError = null;
    _notify();
    final platform = defaultTargetPlatform.name;
    try {
      final outcome = await unlockViaRewardedAd();
      switch (outcome) {
        case RewardOutcome.earned:
          unawaited(TankfulTelemetry.adsRewardEarned(platform: platform));
        case RewardOutcome.dismissed:
          unawaited(TankfulTelemetry.adsRewardDismissed(platform: platform));
        case RewardOutcome.failed:
        case RewardOutcome.timedOut:
          lastError = 'Could not show the ad. Try again.';
          unawaited(
            TankfulTelemetry.adsRewardFailed(
              platform: platform,
              outcome: outcome.name,
            ),
          );
      }
      await refresh();
      return outcome == RewardOutcome.earned;
    } catch (_) {
      lastError = 'Could not show the ad. Try again.';
      unawaited(
        TankfulTelemetry.adsRewardFailed(
          platform: platform,
          outcome: 'error',
        ),
      );
      return false;
    } finally {
      isShowingReward = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
