import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'models/settings.dart';
import 'services/fuel_store.dart';
import 'services/widget_sync.dart';
import 'sync/backup_auth.dart';
import 'sync/backup_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Locale-aware numbers and dates ("12,345.6" vs "12.345,6").
  await initializeDateFormatting();
  final localeName = Intl.canonicalizedLocale(PlatformDispatcher.instance.locale.toString());
  Intl.defaultLocale = Intl.verifiedLocale(
    localeName,
    NumberFormat.localeExists,
    onFailure: (_) => 'en',
  );
  var currency = '';
  try {
    currency = NumberFormat.simpleCurrency(locale: Intl.defaultLocale).currencySymbol;
  } catch (_) {}

  const widgetSync = WidgetSync();
  await widgetSync.init();

  final store = PrefsFuelStore();
  final state = AppState(
    store: store,
    widgetSync: widgetSync,
    defaultSettings: AppSettings.forLocale(localeName, currencySymbol: currency),
  );
  await state.load();

  // Google Drive backup. Its first sync runs in the background, so a slow
  // network never delays opening the app.
  final backup = BackupService(state: state, store: store, auth: GoogleBackupAuth());
  unawaited(backup.init());

  // Was the app cold-started by tapping the home-screen widget?
  var openRefuel = false;
  if (!kIsWeb) {
    try {
      final uri = await HomeWidget.initiallyLaunchedFromHomeWidget()
          .timeout(const Duration(milliseconds: 500));
      openRefuel = WidgetSync.isRefuelUri(uri);
    } catch (_) {}
  }

  // Web build doubles as a design preview:
  // ?demo=1&tab=history&theme=light&vehicle=demo-bike
  var initialTab = 0;
  if (kIsWeb) {
    final q = Uri.base.queryParameters;
    if (q['demo'] == '1' && !state.report.hasFillUps) await state.loadDemoData();
    if (q['theme'] case final t?) {
      final theme = ThemePreference.values.where((v) => v.name == t).firstOrNull;
      if (theme != null) await state.updateSettings(state.settings.copyWith(theme: theme));
    }
    if (q['vehicle'] case final id?) await state.selectVehicle(id);
    initialTab = switch (q['tab']) { 'history' => 1, 'settings' => 2, _ => 0 };
  }

  runApp(TankfulApp(
    state: state,
    openRefuelOnStart: openRefuel,
    initialTab: initialTab,
    widgetTaps: kIsWeb ? null : HomeWidget.widgetClicked,
    backup: backup,
  ));
}
