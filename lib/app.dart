import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'ads/ads_composition.dart';
import 'models/settings.dart';
import 'presentation/ads/ads_scope.dart';
import 'presentation/ads/banner_ad_slot.dart';
import 'presentation/ads/refuel_gate.dart';
import 'services/widget_sync.dart';
import 'sync/backup_scope.dart';
import 'sync/backup_service.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';
import 'ui/home_shell.dart';
import 'ui/navigation.dart';
import 'ui/refuel_screen.dart';
import 'ui/theme.dart';

class TankfulApp extends StatefulWidget {
  const TankfulApp({
    super.key,
    required this.state,
    this.openRefuelOnStart = false,
    this.initialTab = 0,
    this.widgetTaps,
    this.backup,
    this.ads,
  });

  final AppState state;
  final bool openRefuelOnStart;
  final int initialTab;

  /// URIs from home-screen widget taps while the app is running.
  final Stream<Uri?>? widgetTaps;

  /// Google Drive backup; optional so tests and previews can skip it.
  final BackupService? backup;

  /// Ads graph from [main]. Widget tests omit it and get an in-memory fake.
  final AdsComposition? ads;

  @override
  State<TankfulApp> createState() => _TankfulAppState();
}

class _TankfulAppState extends State<TankfulApp> {
  StreamSubscription<Uri?>? _widgetTaps;
  AdsComposition? _ownedAds;

  AdsComposition get _ads => widget.ads ?? _ownedAds!;

  @override
  void initState() {
    super.initState();
    if (widget.ads == null) _ownedAds = AdsComposition.memory();
    // Widget tapped while the app is already running (or backgrounded).
    _widgetTaps = widget.widgetTaps?.listen((uri) {
      if (WidgetSync.isRefuelUri(uri)) _openRefuel();
    }, onError: (Object _) {});
    // Home is always the first route. A cold start from the widget still
    // goes through the gate, after the first frame has a navigator.
    if (widget.openRefuelOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openRefuel();
      });
    }
  }

  void _openRefuel() {
    final ctx = rootNavigatorKey.currentContext;
    if (ctx == null || RefuelScreen.isOpen) return;
    RefuelGate.start(ctx);
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    _ownedAds?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backup = widget.backup;
    final app = AppScope(
      state: widget.state,
      child: AdsScope(
        viewModel: _ads.viewModel,
        child: BannerAdsScope(
          port: _ads.bannerAds,
          child: ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) => MaterialApp(
              title: 'Tankful',
              debugShowCheckedModeBanner: false,
              navigatorKey: rootNavigatorKey,
              theme: TankfulTheme.light(),
              darkTheme: TankfulTheme.dark(),
              themeMode: switch (widget.state.settings.theme) {
                ThemePreference.dark => ThemeMode.dark,
                ThemePreference.light => ThemeMode.light,
                ThemePreference.system => ThemeMode.system,
              },
              // Home is always first. pushNamed("/refuel") stacks the form on it,
              // so saving or closing lands on the dashboard.
              onGenerateRoute: (settings) => switch (Uri.tryParse(settings.name ?? '')?.path) {
                RefuelScreen.route => MaterialPageRoute<void>(
                    settings: settings,
                    fullscreenDialog: true,
                    builder: (_) => RefuelScreen(editId: settings.arguments as String?),
                  ),
                _ => MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => HomeShell(initialTab: widget.initialTab),
                  ),
              },
            ),
          ),
        ),
      ),
    );
    return backup == null ? app : BackupScope(service: backup, child: app);
  }
}
