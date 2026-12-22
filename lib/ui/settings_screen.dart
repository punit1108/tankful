import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/settings.dart';
import '../models/units.dart';
import '../state/app_scope.dart';
import '../sync/backup_scope.dart';
import '../sync/export.dart';
import 'backup_card.dart';
import 'theme.dart';
import 'vehicles.dart';
import 'widgets/bits.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final s = state.settings;
    void update(AppSettings next) {
      HapticFeedback.selectionClick();
      state.updateSettings(next);
    }

    final avg = state.report.averageKmPerL ?? 15.0;
    final per = EfficiencyUnits(s.distanceUnit, s.volumeUnit, EfficiencyFormat.distancePerVolume);
    final per100 =
        EfficiencyUnits(s.distanceUnit, s.volumeUnit, EfficiencyFormat.volumePer100Distance);
    final shown = s.efficiency.fromKmPerLitre(avg);
    final backup = BackupScope.maybeOf(context);
    final backupOn = backup?.enabled ?? false;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
        children: [
          Text('Settings', style: theme.textTheme.headlineLarge),
          const SizedBox(height: 20),
          const SectionLabel('Your vehicles'),
          Card(
            child: Column(
              children: [
                for (final v in state.vehicles) ...[
                  ListTile(
                    leading: Icon(vehicleIcon(v.type)),
                    title: Text(v.name),
                    subtitle: Text(
                      '${v.type.label} · ${state.reportFor(v.id).fillUps.length} fill-ups'
                      '${v.id == state.activeVehicle.id ? ' · on the widget' : ''}',
                    ),
                    trailing: const Icon(Icons.edit_rounded),
                    onTap: () => showVehicleEditor(context, vehicle: v),
                  ),
                  const Divider(indent: 72),
                ],
                ListTile(
                  leading: Icon(Icons.add_circle_rounded, color: TankfulColors.of(context).good),
                  title: const Text('Add a car or bike'),
                  subtitle: const Text('Each vehicle keeps its own log and mileage'),
                  onTap: () => showVehicleEditor(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (backup != null) ...[
            const SectionLabel('Backup & sync'),
            const BackupCard(),
            const SizedBox(height: 20),
          ],
          const SectionLabel('Units'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Labeled(
                    'Distance',
                    SegmentedButton<DistanceUnit>(
                      showSelectedIcon: false,
                      segments: [
                        for (final u in DistanceUnit.values)
                          ButtonSegment(value: u, label: Text(u.label)),
                      ],
                      selected: {s.distanceUnit},
                      onSelectionChanged: (v) => update(s.copyWith(distanceUnit: v.first)),
                    ),
                  ),
                  _Labeled(
                    'Fuel volume',
                    SegmentedButton<VolumeUnit>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: VolumeUnit.liters, label: Text('Litres')),
                        ButtonSegment(value: VolumeUnit.usGallons, label: Text('US gal')),
                        ButtonSegment(value: VolumeUnit.imperialGallons, label: Text('UK gal')),
                      ],
                      selected: {s.volumeUnit},
                      onSelectionChanged: (v) => update(s.copyWith(volumeUnit: v.first)),
                    ),
                  ),
                  _Labeled(
                    'Show mileage as',
                    SegmentedButton<EfficiencyFormat>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: EfficiencyFormat.distancePerVolume,
                          label: Text(per.symbol),
                        ),
                        ButtonSegment(
                          value: EfficiencyFormat.volumePer100Distance,
                          label: Text(per100.symbol),
                        ),
                      ],
                      selected: {s.efficiencyFormat},
                      onSelectionChanged: (v) => update(s.copyWith(efficiencyFormat: v.first)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: state.report.hasMileage ? 'Your average reads ' : 'Example: '),
                        TextSpan(
                          text: '${shown.toStringAsFixed(1)} ${s.efficiency.symbol}',
                          style: TextStyle(
                            fontFamily: TankfulTheme.display,
                            fontWeight: FontWeight.w700,
                            color: TankfulColors.of(context).good,
                          ),
                        ),
                        TextSpan(text: '  ·  ${s.efficiency.description}. '),
                        TextSpan(
                          text: s.efficiency.higherIsBetter ? 'Higher is better.' : 'Lower is better.',
                        ),
                      ]),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your history is stored in exact metric values, so switching units never changes a past fill-up.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Money'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.payments_rounded),
              title: const Text('Currency symbol'),
              subtitle: const Text('Used for fuel prices and running cost'),
              trailing: Text(
                s.currencySymbol.isEmpty ? 'None' : s.currencySymbol,
                style: theme.textTheme.titleMedium,
              ),
              onTap: () async {
                final v = await _editText(context, 'Currency symbol', s.currencySymbol, r'$, €, £, ₹');
                if (v != null) update(s.copyWith(currencySymbol: v));
              },
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemePreference>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemePreference.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Night'),
                    ),
                    ButtonSegment(
                      value: ThemePreference.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Day'),
                    ),
                    ButtonSegment(
                      value: ThemePreference.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('Auto'),
                    ),
                  ],
                  selected: {s.theme},
                  onSelectionChanged: (v) => update(s.copyWith(theme: v.first)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('How Tankful measures'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (icon, text) in const [
                    (
                      Icons.local_gas_station_rounded,
                      'Fill to the brim when you can. Mileage is measured between two full tanks: distance driven divided by the fuel it took to fill back up.',
                    ),
                    (
                      Icons.water_drop_outlined,
                      'Partial top-ups are fine. Their fuel is added to the next full tank, so nothing is lost.',
                    ),
                    (
                      Icons.link_off_rounded,
                      'Forgot to log one? Turn on "I skipped logging a fill-up" next time and Tankful will not measure across the gap.',
                    ),
                    (
                      Icons.functions_rounded,
                      'Your average is total distance over total fuel, so one short trip cannot skew it.',
                    ),
                  ]) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 20, color: TankfulColors.of(context).info),
                        const SizedBox(width: 12),
                        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Data'),
          Card(
            child: Column(
              children: [
                Builder(
                  builder: (tileContext) => ListTile(
                    leading: const Icon(Icons.ios_share_rounded),
                    title: const Text('Export a backup file'),
                    subtitle: const Text('Everything, as a file you can import again. Save it to Drive, email, Files…'),
                    onTap: () => DataExport.shareBackup(tileContext, state),
                  ),
                ),
                const Divider(indent: 72),
                Builder(
                  builder: (tileContext) => ListTile(
                    leading: const Icon(Icons.table_chart_rounded),
                    title: const Text('Export a spreadsheet (CSV)'),
                    subtitle: const Text('All fill-ups with their mileage, for Excel or Google Sheets'),
                    onTap: state.hasAnyFillUps ? () => DataExport.shareCsv(tileContext, state) : null,
                  ),
                ),
                const Divider(indent: 72),
                ListTile(
                  leading: const Icon(Icons.file_open_rounded),
                  title: const Text('Import a backup file'),
                  subtitle: const Text('Merges it in. Nothing already here is lost.'),
                  onTap: () => importBackupFile(context),
                ),
                if (kDebugMode) ...[
                  const Divider(indent: 72),
                  ListTile(
                    leading: const Icon(Icons.auto_awesome_rounded),
                    title: const Text('Load demo data'),
                    subtitle: Text(backupOn
                        ? 'Turn off Drive backup first, so demo data stays out of it.'
                        : 'A car and a bike with six months of fill-ups. Replaces your data.'),
                    enabled: !backupOn,
                    onTap: () async {
                      if (state.report.hasFillUps &&
                          !await _confirm(context, 'Replace your log with demo data?')) {
                        return;
                      }
                      await state.loadDemoData();
                    },
                  ),
                ],
                const Divider(indent: 72),
                ListTile(
                  leading: Icon(Icons.delete_forever_rounded, color: theme.colorScheme.error),
                  title: Text('Clear all fill-ups', style: TextStyle(color: theme.colorScheme.error)),
                  subtitle: const Text('Every vehicle. Vehicles and settings are kept.'),
                  onTap: () async {
                    if (await _confirm(
                      context,
                      backupOn
                          ? 'Delete every fill-up, here and in your Drive backup? You can still go back with a restore point for 7 days.'
                          : 'Delete every fill-up? This cannot be undone.',
                    )) {
                      await state.clearAll();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Legal'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  subtitle: const Text('What Tankful stores, and what Google services receive'),
                  onTap: () => _openLegalPage(context, _privacyPolicyUrl),
                ),
                const Divider(indent: 72),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of Use'),
                  onTap: () => _openLegalPage(context, _termsOfUseUrl),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'Tankful 1.0.0 · Space Grotesk & Inter fonts under the SIL Open Font License',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}

Future<String?> _editText(BuildContext context, String title, String initial, String hint) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

const _privacyPolicyUrl = 'https://github.com/punit1108/tankful/blob/main/PRIVACY.md';
const _termsOfUseUrl = 'https://github.com/punit1108/tankful/blob/main/TERMS.md';

Future<void> _openLegalPage(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!opened) {
    messenger.showSnackBar(const SnackBar(content: Text("Couldn't open that page.")));
  }
}

Future<bool> _confirm(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue')),
      ],
    ),
  );
  return ok ?? false;
}

/// Picks a backup file and merges it in, reporting the outcome.
Future<void> importBackupFile(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final state = AppScope.read(context);
  try {
    final added = await DataExport.pickAndImport(state);
    if (added == null) return;
    messenger.showSnackBar(SnackBar(
      content: Text(added == 0
          ? 'Imported. Everything in that file was already here.'
          : 'Imported $added fill-up${added == 1 ? '' : 's'}.'),
    ));
  } on FormatException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text("Couldn't read that file.")));
  }
}
