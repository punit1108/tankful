import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Displays a number whose digits roll into place like a mechanical
/// odometer. Non-digit characters (".", ",", "-") are drawn as-is.
class RollingNumber extends StatelessWidget {
  const RollingNumber(
    this.text, {
    super.key,
    required this.style,
    this.duration = const Duration(milliseconds: 1100),
    this.rollFromZero = true,
  });

  final String text;
  final TextStyle style;
  final Duration duration;

  /// When true, digits roll up from 0 the first time they appear.
  final bool rollFromZero;

  @override
  Widget build(BuildContext context) {
    final s = style.copyWith(fontFeatures: TankfulTheme.tabular, height: 1.0);
    final painter = TextPainter(
      text: TextSpan(text: '0', style: s),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final size = painter.size;
    painter.dispose();

    final chars = text.characters.toList();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < chars.length; i++)
            if (_isDigit(chars[i]))
              _Digit(
                // Key by position from the right so "9.8" -> "10.2" lines up.
                key: ValueKey('d${chars.length - i}'),
                digit: int.parse(chars[i]),
                size: size,
                style: s,
                // Rightmost digits spin a touch longer, like a real counter.
                duration: duration + Duration(milliseconds: 90 * i),
                rollFromZero: rollFromZero,
              )
            else
              Text(chars[i], style: s, textScaler: MediaQuery.textScalerOf(context)),
        ],
      ),
    );
  }

  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
}

class _Digit extends StatelessWidget {
  const _Digit({
    super.key,
    required this.digit,
    required this.size,
    required this.style,
    required this.duration,
    required this.rollFromZero,
  });

  final int digit;
  final Size size;
  final TextStyle style;
  final Duration duration;
  final bool rollFromZero;

  @override
  Widget build(BuildContext context) {
    final h = size.height;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: rollFromZero ? 0 : digit.toDouble(), end: digit.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size.width,
        height: h,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: h * 10,
            maxHeight: h * 10,
            child: Transform.translate(
              offset: Offset(0, -v * h),
              child: Column(
                children: [
                  for (var d = 0; d < 10; d++)
                    SizedBox(
                      height: h,
                      child: Text(
                        '$d',
                        style: style,
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
