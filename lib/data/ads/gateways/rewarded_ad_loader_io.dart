import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:tankful/data/ads/gateways/rewarded_ad_loader.dart';
import 'package:tankful/data/ads/gateways/rewarded_show_session.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';

/// Mobile Ads SDK rewarded loader. Linked only on dart:io targets.
RewardedAdLoader createRewardedAdLoader() => MobileAdsRewardedLoader();

class MobileAdsRewardedLoader implements RewardedAdLoader {
  @override
  Future<void> initialize() async {
    // Optional comma-separated hashed device ids from AdMob / logcat, e.g.
    // --dart-define=TANKFUL_ADMOB_TEST_DEVICE_IDS=ABCD,EFGH
    // Android emulators are always treated as test devices.
    const fromEnv = String.fromEnvironment('TANKFUL_ADMOB_TEST_DEVICE_IDS');
    final testDevices = <String>{
      'EMULATOR',
      ...fromEnv
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty),
    };
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(testDeviceIds: testDevices.toList()),
    );
    await MobileAds.instance.initialize();
  }

  @override
  Future<RewardOutcome> showRewarded({
    required String unitId,
    required Duration timeout,
  }) {
    final session = RewardedShowSession();
    final completer = Completer<RewardOutcome>();
    RewardedAd? shown;

    void settle(RewardOutcome outcome) {
      if (!completer.isCompleted) completer.complete(outcome);
    }

    unawaited(() async {
      try {
        await RewardedAd.load(
          adUnitId: unitId,
          request: const AdRequest(),
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdLoaded: (ad) {
              shown = ad;
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdDismissedFullScreenContent: (ad) {
                  ad.dispose();
                  settle(session.dismiss());
                },
                onAdFailedToShowFullScreenContent: (ad, error) {
                  ad.dispose();
                  settle(session.fail());
                },
              );
              unawaited(() async {
                try {
                  await ad.show(
                    onUserEarnedReward: (ad, reward) {
                      session.markEarned();
                    },
                  );
                } catch (_) {
                  ad.dispose();
                  settle(session.fail());
                }
              }());
            },
            onAdFailedToLoad: (error) {
              settle(session.fail());
            },
          ),
        );
      } catch (_) {
        settle(session.fail());
      }
    }());

    return Future.any<RewardOutcome>([
      completer.future,
      Future<RewardOutcome>.delayed(timeout, () {
        if (!session.hasOutcome) shown?.dispose();
        return session.timeOut();
      }),
    ]);
  }
}
