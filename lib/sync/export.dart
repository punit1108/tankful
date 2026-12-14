import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../logic/format.dart';
import '../state/app_state.dart';
import 'snapshot.dart';

/// Export and import that need no account: a backup file (lossless, can be
/// imported again) or a spreadsheet (for humans), handed to the phone's share
/// menu, so they can be saved to Drive, email, Files...
abstract final class DataExport {
  static String _stamp(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String backupFileName(DateTime now) => 'tankful-backup-${_stamp(now)}.json';
  static String csvFileName(DateTime now) => 'tankful-fill-ups-${_stamp(now)}.csv';

  /// Every fill-up of every vehicle, in the user's units, oldest first.
  static String fillUpsCsv(AppState state) {
    final s = state.settings;
    final fmt = Fmt(s);
    final rows = <List<Object?>>[
      [
        'vehicle', 'vehicle_type', 'date', 'odometer', 'odometer_unit', 'fuel', 'fuel_unit',
        'full_tank', 'skipped_previous', 'total_cost', 'currency', 'tank_mileage',
        'mileage_unit', 'note',
      ],
    ];
    for (final v in state.vehicles) {
      final report = state.reportFor(v.id);
      for (final f in report.fillUps) {
        final seg = report.segmentEndingAt(f.id);
        rows.add([
          v.name,
          v.type.label,
          f.date.toIso8601String(),
          s.distanceUnit.fromKm(f.odometerKm).toStringAsFixed(1),
          s.distanceUnit.symbol,
          s.volumeUnit.fromLitres(f.volumeL).toStringAsFixed(3),
          s.volumeUnit.symbol,
          f.isFullTank ? 'yes' : 'no',
          f.missedPrevious ? 'yes' : 'no',
          f.totalCost?.toStringAsFixed(2),
          f.totalCost == null ? null : s.currencySymbol,
          seg == null ? null : s.efficiency.fromKmPerLitre(seg.kmPerL).toStringAsFixed(2),
          seg == null ? null : fmt.efficiencyUnit,
          f.note,
        ]);
      }
    }
    return '${rows.map((r) => r.map(_csvCell).join(',')).join('\r\n')}\r\n';
  }

  static String _csvCell(Object? v) {
    final s = v?.toString() ?? '';
    return s.contains(RegExp(r'[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  static Rect? _origin(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  static Future<void> shareBackup(BuildContext context, AppState state) {
    final now = DateTime.now();
    return _share(
      context,
      utf8.encode(state.toSnapshot().encode(pretty: true)),
      backupFileName(now),
      'application/json',
      'Tankful backup',
    );
  }

  static Future<void> shareCsv(BuildContext context, AppState state) {
    final now = DateTime.now();
    return _share(
      context,
      utf8.encode(fillUpsCsv(state)),
      csvFileName(now),
      'text/csv',
      'Tankful fill-ups',
    );
  }

  static Future<void> _share(
    BuildContext context,
    List<int> bytes,
    String name,
    String mime,
    String subject,
  ) async {
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: mime, name: name)],
      fileNameOverrides: [name],
      subject: subject,
      sharePositionOrigin: _origin(context),
    ));
  }

  /// Lets the user pick a backup file and merges it in. Returns the number of
  /// fill-ups added, or null if they cancelled. Throws [FormatException] for
  /// files that aren't Tankful backups.
  static Future<int?> pickAndImport(AppState state) async {
    final files = await FilePicker.pickFiles(dialogTitle: 'Choose a Tankful backup');
    if (files.isEmpty) return null;
    final bytes = await files.single.readAsBytes();
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const FormatException('Not a Tankful backup file.');
    }
    return state.importSnapshot(Snapshot.decode(text));
  }
}
