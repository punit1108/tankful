import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/ads/gateways/admob_banner_ads_port.dart';
import '../../domain/ads/entities/ads_entities.dart';
import '../../domain/ads/gateways/banner_ads_port.dart';
import 'ads_scope.dart';

/// Makes the banner port available to [BannerAdSlot]. The view model stays in
/// [AdsScope]; this scope only carries the platform adapter.
class BannerAdsScope extends InheritedWidget {
  const BannerAdsScope({super.key, required this.port, required super.child});

  final BannerAdsPort port;

  static BannerAdsPort of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<BannerAdsScope>();
    assert(
      scope != null,
      'BannerAdsScope.of() called with no BannerAdsScope ancestor',
    );
    return scope!.port;
  }

  @override
  bool updateShouldNotify(BannerAdsScope oldWidget) => port != oldWidget.port;
}

/// Inline banner for Dashboard (under the landing cluster) and History (header).
///
/// Hidden when policy turns banners off, while a load is in flight, when the
/// load fails, and when inventory is unavailable. A successful load keeps the
/// standard banner height until a platform view is embedded.
class BannerAdSlot extends StatefulWidget {
  const BannerAdSlot({super.key, required this.placement});

  final AdsBannerPlacement placement;

  /// Standard banner height. The strip is empty until a real platform view exists.
  static const double height = 50;

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot> {
  BannerLoadStatus? _status;
  Widget? _adWidget;
  var _loading = false;
  var _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final show = AdsScope.of(context).showBanner;
    if (!show || _loading || _status != null) return;
    final port = BannerAdsScope.of(context);
    final generation = ++_generation;
    _loading = true;
    unawaited(_load(port, generation));
  }

  Future<void> _load(BannerAdsPort port, int generation) async {
    BannerLoadStatus status;
    Widget? adWidget;
    try {
      final result = await port.load(placement: widget.placement);
      status = result.status;
      if (status == BannerLoadStatus.loaded && port is AdMobBannerAdsPort) {
        adWidget = port.widgetFor(widget.placement);
      }
    } catch (_) {
      status = BannerLoadStatus.failed;
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _status = status;
      _adWidget = adWidget;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!AdsScope.of(context).showBanner) return const SizedBox.shrink();
    final status = _status;
    if (status == null ||
        status == BannerLoadStatus.failed ||
        status == BannerLoadStatus.unavailable) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      key: ValueKey<String>('banner-ad-${widget.placement.name}'),
      width: double.infinity,
      height: BannerAdSlot.height,
      child: _adWidget,
    );
  }
}
