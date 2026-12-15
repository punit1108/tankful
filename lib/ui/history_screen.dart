import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ads/entities/ads_entities.dart';
import '../logic/format.dart';
import '../models/fill_up.dart';
import '../presentation/ads/banner_ad_slot.dart';
import '../state/app_scope.dart';
import 'fill_up_tile.dart';
import 'vehicles.dart';
import 'widgets/bits.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final fmt = Fmt(state.settings);
    final fills = state.fillUpsNewestFirst;

    // Group by calendar month, newest first.
    final groups = <DateTime, List<FillUp>>{};
    for (final f in fills) {
      groups.putIfAbsent(DateTime(f.date.year, f.date.month), () => []).add(f);
    }

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('History', style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 4),
                  Text(
                    fills.isEmpty
                        ? state.activeVehicle.name
                        : '${state.activeVehicle.name} · ${fills.length} fill-ups · '
                            '${fmt.distance(state.report.trackedDistanceKm)} tracked',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (state.vehicles.length > 1) ...[
                    const SizedBox(height: 14),
                    const VehicleChips(),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (fills.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long_rounded, size: 56, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No fill-ups yet', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Every fill-up you log shows up here. Swipe one to delete it, tap it to edit.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const BannerAdSlot(placement: AdsBannerPlacement.history),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            sliver: SliverList.list(
              children: [
                for (final entry in groups.entries) ...[
                  SectionLabel(
                    Fmt.monthYear(entry.key),
                    trailing: Text(
                      '${entry.value.length} ${entry.value.length == 1 ? 'fill-up' : 'fill-ups'}'
                      ' · ${fmt.volume(entry.value.fold(0.0, (s, f) => s + f.volumeL))}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < entry.value.length; i++) ...[
                          if (i > 0) const Divider(indent: 72, endIndent: 20),
                          _Swipeable(fillUp: entry.value[i]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const BannerAdSlot(placement: AdsBannerPlacement.history),
              ],
            ),
          ),
      ],
    );
  }
}

class _Swipeable extends StatelessWidget {
  const _Swipeable({required this.fillUp});

  final FillUp fillUp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(fillUp.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: scheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_rounded, color: scheme.onError),
      ),
      onDismissed: (_) async {
        HapticFeedback.mediumImpact();
        final state = AppScope.read(context);
        final messenger = ScaffoldMessenger.of(context);
        final removed = await state.delete(fillUp.id);
        if (removed == null) return;
        messenger.showSnackBar(SnackBar(
          content: const Text('Fill-up deleted. Mileage recalculated.'),
          action: SnackBarAction(label: 'Undo', onPressed: () => state.upsert(removed)),
        ));
      },
      child: FillUpTile(fillUp: fillUp),
    );
  }
}
