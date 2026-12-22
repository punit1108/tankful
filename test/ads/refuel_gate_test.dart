import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tankful/ads/ads_composition.dart';
import 'package:tankful/app.dart';
import 'package:tankful/data/ads/repositories/memory_unlock_quota_repository.dart';
import 'package:tankful/domain/ads/entities/ads_entities.dart';
import 'package:tankful/logic/mileage.dart';
import 'package:tankful/models/fill_up.dart';
import 'package:tankful/models/settings.dart';
import 'package:tankful/models/vehicle.dart';
import 'package:tankful/services/fuel_store.dart';
import 'package:tankful/services/widget_sync.dart';
import 'package:tankful/state/app_state.dart';
import 'package:tankful/ui/refuel_screen.dart';

class _NoopSync extends WidgetSync {
  @override
  Future<void> init() async {}

  @override
  Future<void> push(
    MileageReport report,
    AppSettings settings,
    Vehicle vehicle,
  ) async {}
}

void main() {
  setUp(() {
    RefuelScreen.isOpen = false;
  });

  Future<AppState> stateWithTanks() async {
    final now = DateTime.now();
    final state = AppState(
      store: MemoryFuelStore(
        fillUps: [
          FillUp(
            id: 'a',
            date: now.subtract(const Duration(days: 30)),
            odometerKm: 0,
            volumeL: 40,
          ),
          FillUp(
            id: 'b',
            date: now.subtract(const Duration(days: 15)),
            odometerKm: 500,
            volumeL: 50,
          ),
        ],
      ),
      widgetSync: _NoopSync(),
    );
    await state.load();
    return state;
  }

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> pump(
    WidgetTester tester, {
    required AppState state,
    required AdsComposition ads,
  }) async {
    await phone(tester);
    await tester.pumpWidget(TankfulApp(state: state, ads: ads));
    await tester.pumpAndSettle();
  }

  testWidgets('needs reward shows the unlock sheet and Not now stays put', (
    tester,
  ) async {
    final repo = MemoryUnlockQuotaRepository();
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final ads = AdsComposition.memory(repo: repo);
    addTearDown(ads.dispose);
    await pump(tester, state: await stateWithTanks(), ads: ads);

    await tester.tap(find.text('Log fuel'));
    await tester.pumpAndSettle();

    expect(find.text('Unlock more fill-ups'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(find.text('Unlock more fill-ups'), findsNothing);
    expect(find.text('Log a fill-up'), findsNothing);
  });

  testWidgets('Watch ad opens refuel after the reward is earned', (
    tester,
  ) async {
    final repo = MemoryUnlockQuotaRepository();
    await repo.write(const UnlockQuota(remaining: 0, initialized: true));
    final ads = AdsComposition.memory(repo: repo);
    addTearDown(ads.dispose);
    await pump(tester, state: await stateWithTanks(), ads: ads);

    await tester.tap(find.text('Log fuel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch ad'));
    await tester.pumpAndSettle();

    expect(find.text('Log a fill-up'), findsOneWidget);
  });

  testWidgets('proceed opens refuel without the unlock sheet', (tester) async {
    final ads = AdsComposition.memory();
    addTearDown(ads.dispose);
    await pump(tester, state: await stateWithTanks(), ads: ads);

    await tester.tap(find.text('Log fuel'));
    await tester.pumpAndSettle();

    expect(find.text('Unlock more fill-ups'), findsNothing);
    expect(find.text('Log a fill-up'), findsOneWidget);
  });

  testWidgets('overlapping Log fuel taps open only one refuel route', (
    tester,
  ) async {
    final ads = AdsComposition.memory();
    addTearDown(ads.dispose);
    await pump(tester, state: await stateWithTanks(), ads: ads);

    await tester.tap(find.text('Log fuel'));
    await tester.tap(find.text('Log fuel'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Log a fill-up'), findsOneWidget);
  });
}
