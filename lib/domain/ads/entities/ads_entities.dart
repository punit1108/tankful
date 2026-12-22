enum RewardOutcome { earned, dismissed, failed, timedOut }

enum AdsBannerPlacement { dashboard, history }

enum StartRefuelDecision { proceed, needsReward }

class UnlockQuota {
  const UnlockQuota({required this.remaining, required this.initialized});
  final int remaining;
  final bool initialized;
  UnlockQuota copyWith({int? remaining, bool? initialized}) => UnlockQuota(
        remaining: remaining ?? this.remaining,
        initialized: initialized ?? this.initialized,
      );
}

class AdsPolicy {
  const AdsPolicy({
    required this.adsEnabled,
    required this.bannerEnabled,
    required this.nFree,
    required this.nPerReward,
    required this.rewardTimeout,
  });

  static const defaults = AdsPolicy(
    adsEnabled: true,
    bannerEnabled: true,
    nFree: 3,
    nPerReward: 3,
    rewardTimeout: Duration(milliseconds: 15000),
  );

  final bool adsEnabled;
  final bool bannerEnabled;
  final int nFree;
  final int nPerReward;
  final Duration rewardTimeout;

  bool get isUnlimited => !adsEnabled;

  AdsPolicy copyWith({
    bool? adsEnabled,
    bool? bannerEnabled,
    int? nFree,
    int? nPerReward,
    Duration? rewardTimeout,
  }) =>
      AdsPolicy(
        adsEnabled: adsEnabled ?? this.adsEnabled,
        bannerEnabled: bannerEnabled ?? this.bannerEnabled,
        nFree: nFree ?? this.nFree,
        nPerReward: nPerReward ?? this.nPerReward,
        rewardTimeout: rewardTimeout ?? this.rewardTimeout,
      );
}

class UnlockStatus {
  const UnlockStatus({
    required this.canStartRefuel,
    required this.remaining,
    required this.policy,
  });
  final bool canStartRefuel;
  final int remaining;
  final AdsPolicy policy;
}
