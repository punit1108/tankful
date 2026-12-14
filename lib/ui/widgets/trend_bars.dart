import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class TrendBar {
  const TrendBar({required this.value, required this.label, required this.tooltip, required this.isGood});

  /// Value in display units.
  final double value;
  final String label;
  final String tooltip;
  final bool isGood;
}

/// Recent tanks as bars that grow in with a stagger, plus a dashed average
/// line. Height follows the displayed number; color says good or bad, which
/// keeps "lower is better" units (L/100km) honest.
class TrendBars extends StatelessWidget {
  const TrendBars({super.key, required this.bars, required this.average, this.height = 150});

  final List<TrendBar> bars;
  final double average;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = TankfulColors.of(context);
    final values = [...bars.map((b) => b.value), average];
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    // Start the axis below the smallest bar so tank-to-tank changes are
    // visible, but never so low that small differences look dramatic.
    final floor = (minV - (maxV - minV) * 0.9).clamp(0.0, minV * 0.85);
    double h(double v) => maxV == floor ? 1 : ((v - floor) / (maxV - floor)).clamp(0.04, 1.0);

    return SizedBox(
      height: height + 22,
      child: LayoutBuilder(builder: (context, box) {
        final barArea = height;
        final avgY = barArea * (1 - h(average));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              bottom: 22,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < bars.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Tooltip(
                          message: bars[i].tooltip,
                          triggerMode: TooltipTriggerMode.tap,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: h(bars[i].value)),
                            duration: Duration(milliseconds: 700 + i * 70),
                            curve: Interval(i / (bars.length + 4), 1, curve: Curves.easeOutBack),
                            builder: (context, f, _) {
                              final isLast = i == bars.length - 1;
                              final color = bars[i].isGood ? c.good : c.warn;
                              return Container(
                                height: (barArea * f).clamp(0.0, barArea * 1.08),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: isLast
                                        ? [color, color.withValues(alpha: 0.75)]
                                        : [
                                            color.withValues(alpha: 0.55),
                                            color.withValues(alpha: 0.18),
                                          ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Average line.
            Positioned(
              left: 0,
              right: 0,
              top: avgY,
              child: IgnorePointer(
                child: Row(
                  children: [
                    Expanded(child: CustomPaint(painter: _Dash(theme.colorScheme.onSurface))),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: theme.colorScheme.onSurface,
                      ),
                      child: Text(
                        'avg',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.surface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Row(
                children: [
                  for (final b in bars)
                    Expanded(
                      child: Text(
                        b.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _Dash extends CustomPainter {
  _Dash(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset((x + 4).clamp(0, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_Dash old) => old.color != color;
}
