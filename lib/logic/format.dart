import 'package:intl/intl.dart';

import '../models/settings.dart';

/// Formats canonical values (km, L, km/L) into the user's units.
class Fmt {
  Fmt(this.settings);

  final AppSettings settings;

  NumberFormat _fixed(int decimals) => NumberFormat.decimalPatternDigits(
        decimalDigits: decimals,
      );

  NumberFormat _upTo(int decimals) => NumberFormat.decimalPattern()
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = decimals;

  /// Efficiency number only, e.g. "16.4".
  String efficiency(double kmPerL) {
    final v = settings.efficiency.fromKmPerLitre(kmPerL);
    if (!v.isFinite) return '—';
    return _fixed(v >= 100 ? 0 : 1).format(v);
  }

  String efficiencyWithUnit(double kmPerL) =>
      '${efficiency(kmPerL)} ${settings.efficiency.symbol}';

  String get efficiencyUnit => settings.efficiency.symbol;

  String odometer(double km) =>
      _fixed(0).format(settings.distanceUnit.fromKm(km));

  String distance(double km) =>
      '${_fixed(0).format(settings.distanceUnit.fromKm(km))} ${settings.distanceUnit.symbol}';

  String volumeNumber(double litres) =>
      _upTo(2).format(settings.volumeUnit.fromLitres(litres));

  String volume(double litres) =>
      '${volumeNumber(litres)} ${settings.volumeUnit.symbol}';

  String money(double amount, {int decimals = 2}) {
    final symbol = settings.currencySymbol;
    final n = _fixed(decimals).format(amount);
    return symbol.isEmpty ? n : '$symbol$n';
  }

  /// Price per one display volume unit, e.g. "₹104.20/L".
  String pricePerVolume(double totalCost, double litres) {
    final perUnit = totalCost / settings.volumeUnit.fromLitres(litres);
    return '${money(perUnit)}/${settings.volumeUnit.symbol}';
  }

  /// Cost per one display distance unit, e.g. "₹6.31/km".
  String costPerDistance(double costPerKm) {
    final perUnit = costPerKm * settings.distanceUnit.kmPerUnit;
    return '${money(perUnit)}/${settings.distanceUnit.symbol}';
  }

  /// "6%" from 0.06 (sign dropped; callers say better or worse).
  static String percent(double fraction) {
    final pct = fraction.abs() * 100;
    return pct < 0.95 ? '${pct.toStringAsFixed(1)}%' : '${pct.round()}%';
  }

  /// Parses user input like "12,345.6" or "12345,6" into a number.
  static double? parse(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'[\s_]'), '');
    if (s.isEmpty) return null;
    final lastDot = s.lastIndexOf('.'), lastComma = s.lastIndexOf(',');
    if (lastDot >= 0 && lastComma >= 0) {
      // Whichever separator comes last is the decimal separator.
      final decimal = lastDot > lastComma ? '.' : ',';
      final group = decimal == '.' ? ',' : '.';
      s = s.replaceAll(group, '').replaceAll(decimal, '.');
    } else if (lastComma >= 0) {
      // "12,345" (grouping) vs "45,5" (decimal comma).
      final parts = s.split(',');
      final looksGrouped = parts.length > 2 ||
          (parts.length == 2 && parts[1].length == 3 && parts[0].length <= 3 && parts[0].isNotEmpty);
      s = looksGrouped ? s.replaceAll(',', '') : s.replaceAll(',', '.');
    }
    final v = double.tryParse(s);
    return (v == null || !v.isFinite) ? null : v;
  }

  static String shortDate(DateTime d) => DateFormat.MMMd().format(d);
  static String longDate(DateTime d) => DateFormat.yMMMEd().format(d);
  static String monthYear(DateTime d) => DateFormat.yMMMM().format(d);
  static String time(DateTime d) => DateFormat.jm().format(d);

  /// "Today", "Yesterday", "3 days ago", or a short date.
  static String relativeDay(DateTime d, {DateTime? now}) {
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    final day = DateUtils.dateOnly(d);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff > 1 && diff < 7) return '$diff days ago';
    return shortDate(d);
  }

  /// "just now", "5 min ago", "3 h ago", "yesterday", "Dec 3".
  static String ago(DateTime t, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final d = n.difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24 && DateUtils.dateOnly(n) == DateUtils.dateOnly(t)) {
      return '${d.inHours} h ago';
    }
    return relativeDayInline(t, now: n);
  }

  /// [relativeDay] for use mid-sentence: "filled today", "filled Dec 3".
  static String relativeDayInline(DateTime d, {DateTime? now}) {
    final r = relativeDay(d, now: now);
    return r == 'Today' || r == 'Yesterday' ? r.toLowerCase() : r;
  }
}

/// Tiny local copy of Flutter's DateUtils.dateOnly so this file stays free of
/// UI imports and can run in plain Dart tests.
abstract final class DateUtils {
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
