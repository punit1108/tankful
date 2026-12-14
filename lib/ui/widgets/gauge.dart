import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A 270° instrument-cluster gauge. [fraction] is where the latest tank sits
/// relative to the personal best (1.0); [markerFraction] marks the average.
class MileageGauge extends StatelessWidget {
  const MileageGauge({
    super.key,
    required this.fraction,
    this.markerFraction,
    required this.child,
    this.strokeWidth = 16,
  });

  final double fraction;
  final double? markerFraction;
  final Widget child;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final colors = TankfulColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction),
      duration: const Duration(milliseconds: 1400),
      // A little overshoot reads as a needle settling, not a progress bar.
      curve: Curves.easeOutBack,
      builder: (context, value, child) => CustomPaint(
        painter: _GaugePainter(
          fraction: value,
          marker: markerFraction,
          strokeWidth: strokeWidth,
          track: colors.gaugeTrack,
          start: colors.gaugeStart,
          end: colors.gaugeEnd,
          tick: scheme.onSurfaceVariant,
          markerColor: scheme.onSurface,
        ),
        child: child,
      ),
      child: Padding(
        padding: EdgeInsets.all(strokeWidth * 2.2),
        child: Center(child: child),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.fraction,
    required this.marker,
    required this.strokeWidth,
    required this.track,
    required this.start,
    required this.end,
    required this.tick,
    required this.markerColor,
  });

  final double fraction;
  final double? marker;
  final double strokeWidth;
  final Color track, start, end, tick, markerColor;

  static const _startAngle = math.pi * 0.75; // 135°, bottom-left
  static const _sweep = math.pi * 1.5; // 270°

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2 - strokeWidth * 1.4;
    final center = Offset(size.width / 2, size.height / 2 + radius * 0.06);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Tick marks around the dial.
    const ticks = 36;
    for (var i = 0; i <= ticks; i++) {
      final t = i / ticks;
      final a = _startAngle + _sweep * t;
      final major = i % 6 == 0;
      final r1 = radius + strokeWidth * 0.95;
      final r2 = r1 + (major ? strokeWidth * 0.7 : strokeWidth * 0.35);
      final lit = t <= fraction.clamp(0.0, 1.0);
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * r1,
        center + Offset(math.cos(a), math.sin(a)) * r2,
        Paint()
          ..color = lit
              ? Color.lerp(start, end, t)!.withValues(alpha: major ? 0.95 : 0.7)
              : tick.withValues(alpha: major ? 0.45 : 0.22)
          ..strokeWidth = major ? 2.4 : 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // Track.
    canvas.drawArc(
      rect,
      _startAngle,
      _sweep,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    final f = fraction.clamp(0.0, 1.0);
    if (f > 0.001) {
      // Full-circle gradient: start -> end across the 270° arc, then back to
      // start in the gap, so the round cap at the arc's start stays on-colour.
      final shader = SweepGradient(
        colors: [start, end, end, start],
        stops: const [0, 0.75, 0.86, 1],
        transform: const GradientRotation(_startAngle),
      ).createShader(rect);

      // Soft glow underneath.
      canvas.drawArc(
        rect,
        _startAngle,
        _sweep * f,
        false,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth * 1.4
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
          ..color = Colors.white.withValues(alpha: 0.55),
      );
      canvas.drawArc(
        rect,
        _startAngle,
        _sweep * f,
        false,
        Paint()
          ..shader = shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );

      // Needle tip.
      final a = _startAngle + _sweep * f;
      final tip = center + Offset(math.cos(a), math.sin(a)) * radius;
      canvas.drawCircle(tip, strokeWidth * 0.62, Paint()..color = Colors.white);
      canvas.drawCircle(tip, strokeWidth * 0.32, Paint()..color = Color.lerp(start, end, f)!);
    }

    // Average marker: a small notch across the track.
    final m = marker;
    if (m != null && m > 0) {
      final a = _startAngle + _sweep * m.clamp(0.0, 1.0);
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + dir * (radius - strokeWidth * 0.9),
        center + dir * (radius - strokeWidth * 1.6),
        Paint()
          ..color = markerColor.withValues(alpha: 0.85)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.fraction != fraction ||
      old.marker != marker ||
      old.track != track ||
      old.start != start ||
      old.end != end;
}
