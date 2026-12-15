import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Loads and shows a rewarded ad. Production uses the Mobile Ads SDK;
/// tests pass a fake.
abstract interface class RewardedAdLoader {
  Future<void> initialize();

  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  });
}
