import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'models/settings.dart';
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
  });

  final AppState state;
  final bool openRefuelOnStart;
  final int initialTab;

  /// URIs from home-screen widget taps while the app is running.
  final Stream<Uri?>? widgetTaps;

  /// Google Drive backup; optional so tests and previews can skip it.
  final BackupService? backup;

  @override
  State<TankfulApp> createState() => _TankfulAppState();
}

class _TankfulAppState extends State<TankfulApp> {
  StreamSubscription<Uri?>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    // Widget tapped while the app is already running (or backgrounded).
    _widgetTaps = widget.widgetTaps?.listen((uri) {
      if (WidgetSync.isRefuelUri(uri)) _openRefuel();
    }, onError: (Object _) {});
  }

  void _openRefuel() {
    final nav = rootNavigatorKey.currentState;
    if (nav == null || RefuelScreen.isOpen) return;
    nav.pushNamed(RefuelScreen.route);
  }

  @override
  void dispose() {
    _widgetTaps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backup = widget.backup;
    final app = AppScope(
      state: widget.state,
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
          // "/refuel" builds the stack [home, refuel], so saving or closing
          // the form lands on the dashboard.
          initialRoute: widget.openRefuelOnStart ? RefuelScreen.route : null,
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
    );
    return backup == null ? app : BackupScope(service: backup, child: app);
  }
}
