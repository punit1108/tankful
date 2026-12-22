import 'package:material_ui/material_ui.dart';

import '../../domain/ads/entities/ads_entities.dart';
import 'unlock_quota_view_model.dart';

/// Presents the rewarded-unlock sheet. Returns true only when the ad reward
/// is earned. "Not now" and a dismiss both return false.
Future<bool> showUnlockSheet(
  BuildContext context,
  UnlockQuotaViewModel viewModel,
) async {
  final earned = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _UnlockSheet(viewModel: viewModel),
  );
  return earned ?? false;
}

class _UnlockSheet extends StatelessWidget {
  const _UnlockSheet({required this.viewModel});

  final UnlockQuotaViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final logs = viewModel.status?.policy.nPerReward ??
                AdsPolicy.defaults.nPerReward;
            final error = viewModel.lastError;
            final busy = viewModel.isShowingReward;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Unlock more fill-ups',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text('Watch a short ad to unlock the next $logs logs.'),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final earned = await viewModel.watchAdToUnlock();
                          if (!context.mounted || !earned) return;
                          Navigator.pop(context, true);
                        },
                  child: const Text('Watch ad'),
                ),
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context, false),
                  child: const Text('Not now'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
