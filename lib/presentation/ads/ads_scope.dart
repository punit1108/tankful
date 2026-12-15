import 'package:material_ui/material_ui.dart';

import 'unlock_quota_view_model.dart';

/// Makes [UnlockQuotaViewModel] available to the widget tree and rebuilds
/// dependents when the quota changes.
class AdsScope extends InheritedNotifier<UnlockQuotaViewModel> {
  const AdsScope({
    super.key,
    required UnlockQuotaViewModel viewModel,
    required super.child,
  }) : super(notifier: viewModel);

  static UnlockQuotaViewModel of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AdsScope>();
    assert(scope != null, 'AdsScope.of() called with no AdsScope ancestor');
    return scope!.notifier!;
  }
}
