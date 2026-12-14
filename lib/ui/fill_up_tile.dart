import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../models/fill_up.dart';
import '../state/app_scope.dart';
import 'refuel_screen.dart';
import 'theme.dart';

/// One row in a list of fill-ups. Shows the mileage of the tank this
/// fill-up closed, colored against the average.
class FillUpTile extends StatelessWidget {
  const FillUpTile({super.key, required this.fillUp});

  final FillUp fillUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    final state = AppScope.of(context);
    final fmt = Fmt(state.settings);
    final report = state.reportFor(fillUp.vehicleId);
    final segment = report.segmentEndingAt(fillUp.id);
    final avg = report.averageKmPerL;
    final good = segment != null && avg != null && segment.kmPerL >= avg;

    final details = <String>[
      fmt.volume(fillUp.volumeL),
      if (fillUp.totalCost != null) fmt.money(fillUp.totalCost!),
      if (!fillUp.isFullTank) 'Partial',
      if (fillUp.missedPrevious) 'After a gap',
    ];

    return InkWell(
      onTap: () => Navigator.of(context).pushNamed(RefuelScreen.route, arguments: fillUp.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 20, 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: (fillUp.isFullTank ? c.info : c.warn).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                fillUp.isFullTank ? Icons.local_gas_station_rounded : Icons.water_drop_outlined,
                size: 22,
                color: fillUp.isFullTank ? c.info : c.warn,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${Fmt.shortDate(fillUp.date)} · ${fmt.odometer(fillUp.odometerKm)} ${state.settings.distanceUnit.symbol}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFeatures: TankfulTheme.tabular,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    details.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (segment != null) ...[
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: good ? c.good : c.warn,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        fmt.efficiency(segment.kmPerL),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFamily: TankfulTheme.display,
                          fontWeight: FontWeight.w700,
                          fontFeatures: TankfulTheme.tabular,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    fmt.efficiencyUnit,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
