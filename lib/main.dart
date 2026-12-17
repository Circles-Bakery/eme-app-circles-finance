import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'api/mediadb_api.dart';
import 'l10n/strings.dart';
import 'screens/dashboard_screen.dart';
import 'screens/expense_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/loss_screen.dart';
import 'screens/login_screen.dart';
import 'screens/review_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_state.dart';
import 'theme/bakery_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // DateFormat throws LocaleDataException on web until locale data is
  // loaded; do it once before the first frame so no screen can crash.
  await initializeDateFormatting('es');
  await initializeDateFormatting('en');
  runApp(
    ChangeNotifierProvider(
      create: (ctx) => AppState(MediaDbApi()),
      child: const CirclesBakeryApp(),
    ),
  );
}

/// App entry: shows login until signed in, then the home shell.
class CirclesBakeryApp extends StatefulWidget {
  const CirclesBakeryApp({super.key});

  @override
  State<CirclesBakeryApp> createState() => _CirclesBakeryAppState();
}

class _CirclesBakeryAppState extends State<CirclesBakeryApp> {
  @override
  void initState() {
    super.initState();
    // Restore any existing server session on launch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().loadSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Circles Bakery',
      debugShowCheckedModeBanner: false,
      theme: BakeryTheme.light(),
      home: Consumer<AppState>(
        builder: (ctx, state, _) {
          if (!state.isSignedIn) return const LoginScreen();
          return const HomeShell();
        },
      ),
    );
  }
}

/// Bottom-navigation shell: Dashboard, Expenses, Losses, Review, Inventory.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final pages = <Widget>[
      const DashboardScreen(),
      const ExpenseScreen(),
      const LossScreen(),
      if (state.isManager) const ReviewScreen() else const SizedBox.shrink(),
      if (state.isManager) const InventoryScreen() else const SizedBox.shrink(),
    ];
    final items = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
        icon: const Icon(Icons.dashboard),
        label: L.t('navDashboard'),
      ),
      BottomNavigationBarItem(
        icon: const Icon(Icons.payments),
        label: L.t('navExpenses'),
      ),
      BottomNavigationBarItem(
        icon: const Icon(Icons.delete_outline),
        label: L.t('navLosses'),
      ),
      if (state.isManager)
        BottomNavigationBarItem(
          icon: const Icon(Icons.fact_check),
          label: L.t('navReview'),
        ),
      if (state.isManager)
        BottomNavigationBarItem(
          icon: const Icon(Icons.inventory_2),
          label: L.t('navInventory'),
        ),
    ];
    if (_index >= pages.length) _index = 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(L.t('appTitle')),
        actions: [
          if (state.isManager)
            IconButton(
              tooltip: L.t('settings'),
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen()),
              ),
            ),
          IconButton(
            tooltip: L.t('language'),
            icon: Icon(state.lang == L.es ? Icons.translate : Icons.language),
            onPressed: () =>
                state.setLanguage(state.lang == L.es ? L.en : L.es),
          ),
          IconButton(
            tooltip: state.userId ?? '',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await state.signOut();
            },
          ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: items,
      ),
    );
  }
}

