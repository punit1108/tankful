import 'package:material_ui/material_ui.dart';

import '../state/app_scope.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'refuel_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;

  void _logFuel() => Navigator.of(context).pushNamed(RefuelScreen.route);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final showFab = _tab < 2 && state.report.hasFillUps;
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DashboardScreen(
            onLogFuel: _logFuel,
            onSeeHistory: () => setState(() => _tab = 1),
          ),
          const HistoryScreen(),
          const SettingsScreen(),
        ],
      ),
      floatingActionButton: AnimatedScale(
        scale: showFab ? 1 : 0,
        duration: const Duration(milliseconds: 450),
        curve: showFab ? Curves.elasticOut : Curves.easeIn,
        child: FloatingActionButton.extended(
          heroTag: 'log-fuel',
          onPressed: showFab ? _logFuel : null,
          icon: const Icon(Icons.local_gas_station_rounded),
          label: const Text('Log fuel'),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
