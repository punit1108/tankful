import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tankful/app.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/vehicle.dart';
import 'package:tankful/services/fuel_store.dart';
import 'package:tankful/services/widget_sync.dart';
import 'package:tankful/state/app_state.dart';
import 'package:tankful/sync/backup_service.dart';
import 'package:tankful/sync/export.dart';
import 'package:tankful/sync/snapshot.dart';

import 'fakes.dart';

class _NoopSync extends WidgetSync {
  int pushes = 0;
  @override
  Future<void> init() async {}
  @override
  Future<void> push(MileageReport report, AppSettings settings, Vehicle vehicle) async =>
      pushes++;
}

Future<AppState> _state([List<FillUp> fills = const []]) async {
  final s = AppState(store: MemoryFuelStore(fillUps: fills), widgetSync: _NoopSync());
  await s.load();
  return s;
}

/// Two full tanks, 10 km/L, a couple of weeks ago.
List<FillUp> _twoTanks() {
  final now = DateTime.now();
  return [
    FillUp(id: 'a', date: now.subtract(const Duration(days: 30)), odometerKm: 0, volumeL: 40),
    FillUp(id: 'b', date: now.subtract(const Duration(days: 15)), odometerKm: 500, volumeL: 50),
  ];
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('empty state invites a first fill-up and can load demo data', (tester) async {
    await _phone(tester);
    final state = await _state();
    await tester.pumpWidget(TankfulApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text("Roads? Where we're going, we need data."), findsOneWidget);
    await tester.tap(find.text('Explore with demo data'));
    await tester.pumpAndSettle();

    expect(state.report.segments, isNotEmpty);
    expect(find.text('LATEST TANK'), findsOneWidget);
    expect(find.text('Log fuel'), findsOneWidget);
  });

  testWidgets('log a tank: live preview, save, result sheet', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    await tester.pumpWidget(TankfulApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log fuel'));
    await tester.pumpAndSettle();
    expect(find.text('Log a fill-up'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1100');
    await tester.pump();
    expect(find.textContaining('+600 km since'), findsOneWidget);

    await tester.enterText(fields.at(1), '40');
    await tester.pumpAndSettle();
    expect(find.text('THIS TANK'), findsOneWidget);
    expect(find.text('New best'), findsOneWidget); // 15 km/L beats 10

    await tester.tap(find.text('Save fill-up'));
    await tester.pumpAndSettle();

    expect(state.report.fillUps, hasLength(3));
    expect(state.report.latest!.kmPerL, closeTo(15, 1e-9));
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Great Scott! A new personal best.'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Do it again'));
    await tester.pumpAndSettle();
    expect(find.text('Log a fill-up'), findsNothing);
  });

  testWidgets('an odometer that goes backwards is caught before saving', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    await tester.pumpWidget(TankfulApp(state: state, openRefuelOnStart: true));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '450');
    await tester.enterText(fields.at(1), '30');
    await tester.pump();
    expect(find.textContaining('Must be above 500 km'), findsOneWidget);

    await tester.tap(find.text('Save fill-up'));
    await tester.pumpAndSettle();
    expect(state.report.fillUps, hasLength(2));
    expect(find.text('Log a fill-up'), findsOneWidget);
  });

  testWidgets('partial fill explains itself and saves without a number', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    await tester.pumpWidget(TankfulApp(state: state, openRefuelOnStart: true));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '700');
    await tester.enterText(fields.at(1), '10');
    await tester.tap(find.text('Partial'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Partial top-up'), findsOneWidget);

    await tester.tap(find.text('Save fill-up'));
    await tester.pumpAndSettle();
    expect(state.report.fillUps.last.isFullTank, isFalse);
    expect(find.textContaining('counts toward your next full tank'), findsOneWidget);
  });

  testWidgets('a widget tap while running opens the form once', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    final taps = StreamController<Uri?>();
    addTearDown(taps.close);
    await tester.pumpWidget(TankfulApp(state: state, widgetTaps: taps.stream));
    await tester.pumpAndSettle();
    expect(find.text('Log a fill-up'), findsNothing);

    taps.add(Uri.parse(WidgetSync.refuelUri));
    await tester.pumpAndSettle();
    taps.add(Uri.parse(WidgetSync.refuelUri)); // double tap: no second form
    await tester.pumpAndSettle();
    expect(find.text('Log a fill-up'), findsOneWidget);

    // Closing returns to the dashboard.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('LATEST TANK'), findsOneWidget);
  });

  testWidgets('switching units updates the display', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    await tester.pumpWidget(TankfulApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Miles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US gal'));
    await tester.pumpAndSettle();
    expect(state.settings.efficiency.symbol, 'mpg');

    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('mpg'), findsWidgets);
    // Stored values never change.
    expect(state.report.fillUps.last.odometerKm, 500);
  });

  testWidgets('add a bike, switch to it, and log a fill-up for it', (tester) async {
    await _phone(tester);
    final state = await _state(_twoTanks());
    await tester.pumpWidget(TankfulApp(state: state));
    await tester.pumpAndSettle();

    // Open the garage from the vehicle name and add a bike.
    await tester.tap(find.text('My car'));
    await tester.pumpAndSettle();
    expect(find.text('Your garage'), findsOneWidget);
    await tester.tap(find.text('Add a vehicle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Weekend bike');
    await tester.tap(find.text('Bike'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to garage'));
    await tester.pumpAndSettle();

    expect(state.vehicles, hasLength(2));
    expect(state.activeVehicle.name, 'Weekend bike');
    expect(find.text('Log the first fill-up for Weekend bike'), findsOneWidget);

    // Two fills for the bike: 45 km/L is normal here, so no "unusual" warning.
    for (final (odo, litres) in [('2000', '8'), ('2360', '8')]) {
      await tester.tap(find.textContaining('Log the first fill-up').evaluate().isNotEmpty
          ? find.textContaining('Log the first fill-up')
          : find.text('Log fuel'));
      await tester.pumpAndSettle();
      expect(find.text('LOGGING FOR'), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), odo);
      await tester.enterText(fields.at(1), litres);
      await tester.pumpAndSettle();
      expect(find.textContaining('unusually'), findsNothing);
      await tester.tap(find.text('Save fill-up'));
      await tester.pumpAndSettle();
      if (find.byType(BottomSheet).evaluate().isNotEmpty) {
        await tester.tap(find.text('Nice'));
        await tester.pumpAndSettle();
      }
    }

    final bike = state.activeVehicle;
    expect(state.reportFor(bike.id).latest!.kmPerL, closeTo(45, 1e-9));
    // The car's numbers are untouched.
    final car = state.vehicles.firstWhere((v) => v.id != bike.id);
    expect(state.reportFor(car.id).latest!.kmPerL, closeTo(10, 1e-9));

    // Chips switch back to the car.
    await tester.tap(find.text('My car').first);
    await tester.pumpAndSettle();
    expect(state.activeVehicle.id, car.id);
  });

  group('backup & data', () {
    Future<(AppState, BackupService)> setup({
      List<FillUp> fills = const [],
      bool available = true,
      FakeRemote? drive,
    }) async {
      final store = MemoryFuelStore(fillUps: fills);
      final state = AppState(store: store, widgetSync: _NoopSync());
      await state.load();
      final backup = BackupService(
        state: state,
        store: store,
        auth: FakeAuth(available: available),
        remote: drive ?? FakeRemote(),
        debounce: const Duration(milliseconds: 5),
        listenToLifecycle: false,
      );
      await backup.init();
      return (state, backup);
    }

    testWidgets('a build without Google set up says so and still offers export', (tester) async {
      await _phone(tester);
      final (state, backup) = await setup(fills: _twoTanks(), available: false);
      await tester.pumpWidget(TankfulApp(state: state, backup: backup, initialTab: 2));
      await tester.pumpAndSettle();
      expect(find.text('BACKUP & SYNC'), findsOneWidget);
      expect(find.textContaining("doesn't include Google sign-in yet"), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Export a backup file'), 300);
      expect(find.text('Export a spreadsheet (CSV)'), findsOneWidget);
      expect(find.text('Import a backup file'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Privacy Policy'), 300);
      expect(find.text('Terms of Use'), findsOneWidget);
    });

    testWidgets('turning on Drive backup from Settings', (tester) async {
      await _phone(tester);
      final drive = FakeRemote();
      final (state, backup) = await setup(fills: _twoTanks(), drive: drive);
      await tester.pumpWidget(TankfulApp(state: state, backup: backup, initialTab: 2));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      expect(backup.status, BackupStatus.upToDate);
      expect(find.text('Backed up just now'), findsOneWidget);
      expect(find.text('Google Drive · driver@example.com'), findsOneWidget);
      expect(find.text('Delete account'), findsOneWidget);
      expect(Snapshot.decode(drive.current!).fillUps, hasLength(2));

      // Demo data is locked while backup is on.
      await tester.scrollUntilVisible(find.text('Load demo data'), 300);
      expect(find.textContaining('Turn off Drive backup first'), findsOneWidget);
    });

    testWidgets('deleting the account from Settings removes the Drive backup', (tester) async {
      await _phone(tester);
      final drive = FakeRemote();
      final (state, backup) = await setup(fills: _twoTanks(), drive: drive);
      await tester.pumpWidget(TankfulApp(state: state, backup: backup, initialTab: 2));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign in with Google'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your Tankful account?'), findsOneWidget);
      await tester.tap(find.text('Delete account').last);
      await tester.pumpAndSettle();

      expect(backup.status, BackupStatus.off);
      expect(drive.current, isNull);
      expect(state.allFillUps, hasLength(2));
      expect(find.text('Sign in with Google'), findsOneWidget);
    });

    testWidgets('fresh install: one tap restores from Google Drive', (tester) async {
      await _phone(tester);
      final drive = FakeRemote();
      final (oldState, oldBackup) = await setup(fills: _twoTanks(), drive: drive);
      await oldBackup.connect();
      oldBackup.dispose();
      expect(oldState.allFillUps, hasLength(2));

      final (state, backup) = await setup(drive: drive); // reinstalled
      await tester.pumpWidget(TankfulApp(state: state, backup: backup));
      await tester.pumpAndSettle();
      expect(find.text('Restore from Google Drive'), findsOneWidget);

      await tester.tap(find.text('Restore from Google Drive'));
      await tester.pumpAndSettle();
      expect(state.allFillUps, hasLength(2));
      expect(find.text('LATEST TANK'), findsOneWidget);
    });
  });

  test('spreadsheet export: one row per fill-up, in the user\'s units', () async {
    final store = MemoryFuelStore(fillUps: _twoTanks());
    final state = AppState(store: store, widgetSync: _NoopSync());
    await state.load();
    final csv = DataExport.fillUpsCsv(state);
    final lines = csv.trim().split('\r\n');
    expect(lines, hasLength(3));
    expect(lines.first, startsWith('vehicle,vehicle_type,date,odometer'));
    expect(lines.last, contains(',10.00,km/L,'));
    expect(DataExport.backupFileName(DateTime(2026, 12, 14)), 'tankful-backup-2026-12-14.json');
  });
}
