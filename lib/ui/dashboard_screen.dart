import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ads/entities/ads_entities.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/mileage.dart';
import '../models/settings.dart';
import '../presentation/ads/banner_ad_slot.dart';
import '../state/app_scope.dart';
import 'fill_up_tile.dart';
import '../sync/backup_scope.dart';
import '../sync/backup_service.dart';
import 'backup_card.dart';
import 'settings_screen.dart' show importBackupFile;
import 'theme.dart';
import 'vehicles.dart';
import 'widgets/bits.dart';
import 'widgets/gauge.dart';
import 'widgets/rolling_number.dart';
import 'widgets/trend_bars.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onLogFuel, required this.onSeeHistory});

  final VoidCallback onLogFuel;
  final VoidCallback onSeeHistory;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final report = state.report;
    final settings = state.settings;

    if (!report.hasFillUps) return _EmptyDashboard(onLogFuel: onLogFuel);

    final fmt = Fmt(settings);
    final insight = Insight.from(report, settings, type: state.activeVehicle.type);
    final recent = state.fillUpsNewestFirst.take(3).toList();

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            sliver: SliverList.list(
              children: [
                _Header(report: report),
                const SizedBox(height: 12),
                const VehicleChips(),
                const SizedBox(height: 16),
                EntryMotion(child: _HeroCard(report: report, fmt: fmt)),
                const SizedBox(height: 14),
                // Keep the banner in the first viewport under the cluster.
                const BannerAdSlot(placement: AdsBannerPlacement.dashboard),
                const SizedBox(height: 14),
                EntryMotion(
                  delay: const Duration(milliseconds: 90),
                  child: InsightCard(insight: insight),
                ),
                if (report.segments.length >= 2) ...[
                  const SizedBox(height: 14),
                  EntryMotion(
                    delay: const Duration(milliseconds: 170),
                    child: _TrendCard(report: report, settings: settings),
                  ),
                ],
                const SizedBox(height: 24),
                const SectionLabel('At a glance'),
                EntryMotion(
                  delay: const Duration(milliseconds: 240),
                  child: _StatsGrid(report: report, fmt: fmt),
                ),
                const SizedBox(height: 24),
                SectionLabel(
                  'Recent fill-ups',
                  trailing: TextButton(onPressed: onSeeHistory, child: const Text('See all')),
                ),
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        if (i > 0) const Divider(indent: 72, endIndent: 20),
                        FillUpTile(fillUp: recent[i]),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.report});

  final MileageReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hour = DateTime.now().hour;
    final greeting = hour < 5
        ? 'Late drive?'
        : hour < 12
            ? 'Good morning'
            : hour < 17
                ? 'Good afternoon'
                : 'Good evening';
    final last = report.lastFillUp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          last == null ? greeting : '$greeting · filled ${Fmt.relativeDayInline(last.date)}',
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        const VehicleSwitcherTitle(),
      ],
    );
  }
}

/// The instrument cluster. Always dark, like a real dashboard at night.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.report, required this.fmt});

  final MileageReport report;
  final Fmt fmt;

  @override
  Widget build(BuildContext context) {
    final dark = TankfulTheme.dark();
    return Theme(
      data: dark,
      child: Builder(builder: (context) {
        final theme = Theme.of(context);
        final c = TankfulColors.of(context);
        final latest = report.latest;
        final vs = report.latestVsAverage;
        final avg = report.averageKmPerL;
        final best = report.bestKmPerL;

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [c.heroTop, c.heroBottom],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'LATEST TANK',
                    style: theme.textTheme.labelMedium?.copyWith(
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: report.latestIsPersonalBest
                          ? const TrendChip(better: true, label: 'Personal best', dense: true)
                          : vs == null
                              ? const SizedBox.shrink()
                              : TrendChip(
                                  better: vs.abs() < 0.01 ? null : vs > 0,
                                  label: vs.abs() < 0.01
                                      ? 'On average'
                                      : '${Fmt.percent(vs)} ${vs > 0 ? 'better' : 'worse'}',
                                  dense: true,
                                ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              AspectRatio(
                aspectRatio: 1.18,
                child: MileageGauge(
                  fraction: report.gaugeFraction,
                  markerFraction: report.averageGaugeFraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (latest == null)
                        Text('--', style: theme.textTheme.displayLarge)
                      else
                        FittedBox(
                          child: RollingNumber(
                            fmt.efficiency(latest.kmPerL),
                            style: theme.textTheme.displayLarge!.copyWith(fontSize: 64),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        fmt.efficiencyUnit,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: c.good,
                          fontFamily: TankfulTheme.display,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (latest == null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Next full tank\nunlocks your first number',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 4),
                        Text(
                          '${fmt.distance(latest.distanceKm)} on ${fmt.volume(latest.fuelL)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _HeroStat(
                      label: 'Average',
                      value: avg == null ? '--' : fmt.efficiency(avg),
                      dot: Colors.white,
                    ),
                  ),
                  Container(width: 1, height: 32, color: Colors.white.withValues(alpha: 0.08)),
                  Expanded(
                    child: _HeroStat(
                      label: 'Best',
                      value: best == null ? '--' : fmt.efficiency(best),
                      dot: c.good,
                    ),
                  ),
                  Container(width: 1, height: 32, color: Colors.white.withValues(alpha: 0.08)),
                  Expanded(
                    child: _HeroStat(
                      label: 'Tanks',
                      value: '${report.segments.length}',
                      dot: c.info,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value, required this.dot});

  final String label;
  final String value;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            )),
          ],
        ),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleLarge?.copyWith(
          fontFeatures: TankfulTheme.tabular,
        )),
      ],
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.report, required this.settings});

  final MileageReport report;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = Fmt(settings);
    final units = settings.efficiency;
    final recent = report.segments.length > 10
        ? report.segments.sublist(report.segments.length - 10)
        : report.segments;
    final avgKmPerL = report.averageKmPerL!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Last ${recent.length} tanks', style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: TankfulTheme.display,
                    fontWeight: FontWeight.w700,
                  )),
                ),
                Text(
                  units.higherIsBetter ? 'higher is better' : 'lower is better',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            TrendBars(
              average: units.fromKmPerLitre(avgKmPerL),
              bars: [
                for (final s in recent)
                  TrendBar(
                    value: units.fromKmPerLitre(s.kmPerL),
                    label: Fmt.shortDate(s.end.date).split(' ').first,
                    tooltip: '${Fmt.shortDate(s.end.date)} · ${fmt.efficiencyWithUnit(s.kmPerL)}',
                    isGood: s.kmPerL >= avgKmPerL,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.report, required this.fmt});

  final MileageReport report;
  final Fmt fmt;

  @override
  Widget build(BuildContext context) {
    final c = TankfulColors.of(context);
    final avg = report.averageKmPerL;
    final bestSegment = report.segments.isEmpty
        ? null
        : report.segments.reduce((a, b) => a.kmPerL >= b.kmPerL ? a : b);
    final tiles = <Widget>[
      StatTile(
        icon: Icons.speed_rounded,
        label: 'Average',
        value: avg == null ? '--' : fmt.efficiencyWithUnit(avg),
        caption: report.segments.isEmpty
            ? 'needs two full tanks'
            : 'over ${report.segments.length} ${report.segments.length == 1 ? 'tank' : 'tanks'}',
        accent: c.info,
      ),
      StatTile(
        icon: Icons.emoji_events_rounded,
        label: 'Best tank',
        value: bestSegment == null ? '--' : fmt.efficiencyWithUnit(bestSegment.kmPerL),
        caption: bestSegment == null ? 'still to come' : Fmt.shortDate(bestSegment.end.date),
        accent: c.good,
      ),
      StatTile(
        icon: Icons.route_rounded,
        label: 'Distance tracked',
        value: fmt.distance(report.trackedDistanceKm),
        caption: 'since ${Fmt.shortDate(report.fillUps.first.date)}',
        accent: c.info,
      ),
      StatTile(
        icon: Icons.water_drop_rounded,
        label: 'Fuel logged',
        value: fmt.volume(report.totalFuelL),
        caption: '${report.fillUps.length} fill-ups',
        accent: c.warn,
      ),
      if (report.costPerKm != null)
        StatTile(
          icon: Icons.payments_rounded,
          label: 'Running cost',
          value: fmt.costPerDistance(report.costPerKm!),
          caption: 'fuel only',
          accent: c.good,
        ),
      if (report.totalCost != null)
        StatTile(
          icon: Icons.account_balance_wallet_rounded,
          label: 'Total spent',
          value: fmt.money(report.totalCost!, decimals: 0),
          caption: 'on fuel',
          accent: c.warn,
        ),
    ];
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 12),
                Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard({required this.onLogFuel});

  final VoidCallback onLogFuel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final backup = BackupScope.maybeOf(context);
    final vehicle = state.activeVehicle;
    final insight = Insight.from(state.report, state.settings, type: vehicle.type);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        children: [
          _Header(report: state.report),
          const SizedBox(height: 12),
          const VehicleChips(),
          const SizedBox(height: 20),
          SizedBox(
            height: 240,
            child: Theme(
              data: TankfulTheme.dark(),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF1A2030), Color(0xFF0E1117)],
                  ),
                ),
                child: MileageGauge(
                  fraction: 0.62,
                  markerFraction: 0.5,
                  child: Icon(vehicleIcon(vehicle.type), size: 56, color: Palette.volt),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const BannerAdSlot(placement: AdsBannerPlacement.dashboard),
          const SizedBox(height: 32),
          Text(insight.title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(insight.body, style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          )),
          const SizedBox(height: 28),
          Pressable(
            child: FilledButton.icon(
              onPressed: onLogFuel,
              icon: const Icon(Icons.local_gas_station_rounded),
              label: Text(state.vehicles.length > 1
                  ? 'Log the first fill-up for ${vehicle.name}'
                  : 'Log your first fill-up'),
            ),
          ),
          if (!state.hasAnyFillUps) ...[
            if (backup != null &&
                backup.isAvailable &&
                (!backup.enabled || backup.status == BackupStatus.needsSignIn)) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: backup.isBusy ? null : () => connectDriveBackup(context, backup),
                icon: const Icon(Icons.cloud_download_rounded),
                label: const Text('Restore from Google Drive'),
              ),
            ],
            if (kDebugMode) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => state.loadDemoData(),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Explore with demo data'),
              ),
            ],
            TextButton.icon(
              onPressed: () => importBackupFile(context),
              icon: const Icon(Icons.file_open_rounded),
              label: const Text('Import a backup file'),
            ),
          ],
          const SizedBox(height: 32),
          Card(
            child: ListTile(
              leading: const Icon(Icons.widgets_rounded),
              title: const Text('Add the home-screen widget'),
              subtitle: const Text(
                'It shows your latest mileage. Tap it at the pump to log a fill-up in seconds.',
              ),
              contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            ),
          ),
        ],
      ),
    );
  }
}
