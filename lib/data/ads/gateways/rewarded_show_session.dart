import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Maps rewarded-ad callbacks onto one [RewardOutcome].
///
/// The first terminal event wins. A reward earned before dismiss or timeout
/// stays [RewardOutcome.earned] so a slow close does not drop the unlock.
class RewardedShowSession {
  var _earned = false;
  RewardOutcome? _outcome;

  bool get earned => _earned;

  bool get hasOutcome => _outcome != null;

  void markEarned() {
    _earned = true;
  }

  RewardOutcome dismiss() {
    return _lock(_earned ? RewardOutcome.earned : RewardOutcome.dismissed);
  }

  RewardOutcome fail() => _lock(RewardOutcome.failed);

  RewardOutcome timeOut() {
    return _lock(_earned ? RewardOutcome.earned : RewardOutcome.timedOut);
  }

  RewardOutcome _lock(RewardOutcome value) => _outcome ??= value;
}
