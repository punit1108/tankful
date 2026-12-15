import 'package:flutter/widgets.dart';
import 'package:tankful/domain/ads/gateways/banner_ads_port.dart';

/// A loaded banner and the callback that releases its platform view.
class LoadedBannerHandle {
  const LoadedBannerHandle({required this.widget, required this.dispose});

  final Widget widget;
  final VoidCallback dispose;
}

/// Loads a banner without the ads domain importing Flutter widgets.
abstract interface class BannerAdLoader {
  Future<BannerLoadStatus> load({
    required String unitId,
    required void Function(LoadedBannerHandle handle) onLoaded,
  });
}
