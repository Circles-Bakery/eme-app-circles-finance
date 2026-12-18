import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';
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
import 'core/ph.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // DateFormat throws LocaleDataException on web until locale data is
  // loaded; do it once before the first frame so no screen can crash.
  await initializeDateFormatting('es');
  await initializeDateFormatting('en');
  await DioUtil.init();
  await OpenI().initialize({
    'mediadb': '$emeServer/site/mediadb',
    'siteroot': emeServer,
    'catalogid': 'site/catalog',
  });
  runApp(const ProviderScope(child: CirclesBakeryApp()));
}

/// App entry: shows login until the SDK reports a signed-in user, then the
/// home shell.
class CirclesBakeryApp extends ConsumerWidget {
  const CirclesBakeryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final Widget home;
    if (auth.isAuthenticated) {
      home = const HomeShell();
    } else if (auth.status == AuthStatus.initial) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else {
      home = const LoginScreen();
    }
    return MaterialApp(
      title: 'Circles Bakery',
      debugShowCheckedModeBanner: false,
      theme: BakeryTheme.light(),
      home: home,
    );
  }
}

/// Bottom-navigation shell: Dashboard, Expenses, Losses, Review, Inventory.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isManager = ref.watch(isManagerProvider);
    final lang = ref.watch(languageProvider);
    final userId = ref.watch(userIdProvider);
    final pages = <Widget>[
      const DashboardScreen(),
      const ExpenseScreen(),
      const LossScreen(),
      if (isManager) const ReviewScreen() else const SizedBox.shrink(),
      if (isManager) const InventoryScreen() else const SizedBox.shrink(),
    ];
    final items = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
        icon: const Icon(Ph.squaresFour),
        label: L.t('navDashboard'),
      ),
      BottomNavigationBarItem(
        icon: const Icon(Ph.money),
        label: L.t('navExpenses'),
      ),
      BottomNavigationBarItem(
        icon: const Icon(Ph.trash),
        label: L.t('navLosses'),
      ),
      if (isManager)
        BottomNavigationBarItem(
          icon: const Icon(Ph.listChecks),
          label: L.t('navReview'),
        ),
      if (isManager)
        BottomNavigationBarItem(
          icon: const Icon(Ph.package),
          label: L.t('navInventory'),
        ),
    ];
    if (_index >= pages.length) _index = 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(L.t('appTitle')),
        actions: [
          if (isManager)
            IconButton(
              tooltip: L.t('settings'),
              icon: const Icon(Ph.gear),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen()),
              ),
            ),
          IconButton(
            tooltip: L.t('language'),
            icon: Icon(lang == L.es ? Ph.translate : Ph.globe),
            onPressed: () => ref
                .read(languageProvider.notifier)
                .set(lang == L.es ? L.en : L.es),
          ),
          IconButton(
            tooltip: userId ?? '',
            icon: const Icon(Ph.signOut),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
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

