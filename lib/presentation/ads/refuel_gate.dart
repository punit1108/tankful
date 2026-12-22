import 'package:material_ui/material_ui.dart';

import '../../domain/ads/entities/ads_entities.dart';
import '../../ui/refuel_screen.dart';
import 'ads_scope.dart';
import 'unlock_sheet.dart';

/// Decides whether a fill-up can start, or whether the driver must watch a
/// rewarded ad first.
class RefuelGate {
  /// True while quota / unlock-sheet work is running (before navigation).
  static bool _inFlight = false;

  static Future<void> start(BuildContext context) async {
    if (_inFlight || RefuelScreen.isOpen) return;
    _inFlight = true;
    var shouldOpen = false;
    try {
      final vm = AdsScope.of(context);
      final decision = await vm.requestStartRefuel();
      if (!context.mounted || RefuelScreen.isOpen) return;
      if (decision == StartRefuelDecision.proceed) {
        shouldOpen = true;
      } else {
        final earned = await showUnlockSheet(context, vm);
        if (!context.mounted || RefuelScreen.isOpen) return;
        shouldOpen = earned;
      }
    } finally {
      _inFlight = false;
    }
    if (!shouldOpen || !context.mounted || RefuelScreen.isOpen) return;
    // Claim the slot before awaiting navigation so overlapping taps bail out
    // (initState also sets this; dispose clears it on the real screen).
    RefuelScreen.isOpen = true;
    await Navigator.of(context).pushNamed(RefuelScreen.route);
  }
}
