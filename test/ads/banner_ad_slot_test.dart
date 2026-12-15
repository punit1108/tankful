import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tankful/data/ads/config/static_ads_remote_config.dart';
import 'package:tankful/data/ads/gateways/admob_banner_ads_port.dart';
import 'package:tankful/data/ads/gateways/admob_unit_ids.dart';
import 'package:tankful/data/ads/gateways/banner_ad_loader.dart';
import 'package:tankful/data/ads/gateways/fake_ads_gateway.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';
import 'package:tankful/domain/ads/usecases/ensure_can_start_refuel.dart';
import 'package:tankful/domain/ads/usecases/get_unlock_status.dart';
import 'package:tankful/domain/ads/usecases/unlock_via_rewarded_ad.dart';
import 'package:tankful/presentation/ads/ads_scope.dart';
import 'package:tankful/presentation/ads/banner_ad_slot.dart';
import 'package:tankful/presentation/ads/unlock_quota_view_model.dart';

class _ScriptedBannerPort implements BannerAdsPort {
  _ScriptedBannerPort(this.status);

  final BannerLoadStatus status;
  int loads = 0;

  @override
  Future<BannerLoadResult> load({required AdsBannerPlacement placement}) async {
    loads++;
    return BannerLoadResult(status);
  }

  @override
  void dispose() {}
}

void main() {
  UnlockQuotaViewModel? vm;

  Future<UnlockQuotaViewModel> createVm(AdsPolicy policy) async {
    final repo = MemoryUnlockQuotaRepository();
    final config = StaticAdsRemoteConfig(policy);
    final created = UnlockQuotaViewModel(
      getUnlockStatus: GetUnlockStatus(repo: repo, config: config),
      ensureCanStartRefuel: EnsureCanStartRefuel(repo: repo, config: config),
      unlockViaRewardedAd: UnlockViaRewardedAd(
        repo: repo,
        config: config,
        gateway: FakeAdsGateway(),
      ),
      config: config,
    );
    vm = created;
    return created;
  }

  tearDown(() {
    vm?.dispose();
    vm = null;
  });

  Future<void> pump(
    WidgetTester tester, {
    required AdsPolicy policy,
    required _ScriptedBannerPort port,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdsScope(
          viewModel: await createVm(policy),
          child: BannerAdsScope(
            port: port,
            child: const Scaffold(
              body: BannerAdSlot(placement: AdsBannerPlacement.dashboard),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('hides when banner_enabled is false and does not load', (
    tester,
  ) async {
    final port = _ScriptedBannerPort(BannerLoadStatus.loaded);
    await pump(
      tester,
      policy: AdsPolicy.defaults.copyWith(bannerEnabled: false),
      port: port,
    );

    expect(find.byKey(const ValueKey('banner-ad-dashboard')), findsNothing);
    expect(tester.getSize(find.byType(BannerAdSlot)).height, 0);
    expect(port.loads, 0);
  });

  testWidgets('hides when ads are disabled', (tester) async {
    final port = _ScriptedBannerPort(BannerLoadStatus.loaded);
    await pump(
      tester,
      policy: AdsPolicy.defaults.copyWith(adsEnabled: false),
      port: port,
    );

    expect(find.byKey(const ValueKey('banner-ad-dashboard')), findsNothing);
    expect(port.loads, 0);
  });

  testWidgets('hides when the banner fails to load', (tester) async {
    final port = _ScriptedBannerPort(BannerLoadStatus.failed);
    await pump(tester, policy: AdsPolicy.defaults, port: port);

    expect(find.byKey(const ValueKey('banner-ad-dashboard')), findsNothing);
    expect(tester.getSize(find.byType(BannerAdSlot)).height, 0);
    expect(port.loads, 1);
  });

  testWidgets('unavailable inventory collapses the slot', (tester) async {
    final port = _ScriptedBannerPort(BannerLoadStatus.unavailable);
    await pump(tester, policy: AdsPolicy.defaults, port: port);

    expect(find.byKey(const ValueKey('banner-ad-dashboard')), findsNothing);
    expect(tester.getSize(find.byType(BannerAdSlot)).height, 0);
    expect(port.loads, 1);
  });

  testWidgets('a loaded banner keeps the slot height', (tester) async {
    final port = _ScriptedBannerPort(BannerLoadStatus.loaded);
    await pump(tester, policy: AdsPolicy.defaults, port: port);

    expect(find.byKey(const ValueKey('banner-ad-dashboard')), findsOneWidget);
    expect(
      tester.getSize(find.byType(BannerAdSlot)).height,
      BannerAdSlot.height,
    );
    expect(port.loads, 1);
  });

  testWidgets('shows the widget from an AdMob banner port', (tester) async {
    final port = AdMobBannerAdsPort(
      ids: const AdMobUnitIds(
        appId: 'app',
        rewardedUnitId: 'reward',
        bannerUnitId: 'banner',
      ),
      loader: _WidgetBannerLoader(const Text('ad-body')),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdsScope(
          viewModel: await createVm(AdsPolicy.defaults),
          child: BannerAdsScope(
            port: port,
            child: const Scaffold(
              body: BannerAdSlot(placement: AdsBannerPlacement.dashboard),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ad-body'), findsOneWidget);
    expect(
      tester.getSize(find.byType(BannerAdSlot)).height,
      BannerAdSlot.height,
    );
  });
}

class _WidgetBannerLoader implements BannerAdLoader {
  _WidgetBannerLoader(this.child);

  final Widget child;

  @override
  Future<BannerLoadStatus> load({
    required String unitId,
    required void Function(LoadedBannerHandle handle) onLoaded,
  }) async {
    onLoaded(LoadedBannerHandle(widget: child, dispose: () {}));
    return BannerLoadStatus.loaded;
  }
}
