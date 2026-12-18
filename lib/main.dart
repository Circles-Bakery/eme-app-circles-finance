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
import 'core/desktop.dart';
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

/// App shell: a sidebar on desktop, bottom navigation in the compact layout.
/// Pages: Dashboard, Expenses, Losses, Review, Inventory (+ Settings).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  /// Keeps each page's state when a window resize switches layouts.
  final _pageKeys = List.generate(6, (_) => GlobalKey());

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
    final destinations = <(IconData, String)>[
      (Ph.squaresFour, L.t('navDashboard')),
      (Ph.money, L.t('navExpenses')),
      (Ph.trash, L.t('navLosses')),
      if (isManager) (Ph.listChecks, L.t('navReview')),
      if (isManager) (Ph.package, L.t('navInventory')),
    ];
    final desktop = isDesktop(context);
    // Settings is a sidebar page on desktop and a pushed route when compact.
    if (desktop && isManager) {
      pages.add(const SettingsScreen());
      destinations.add((Ph.gear, L.t('settings')));
    }
    if (_index >= destinations.length) _index = 0;

    final body = KeyedSubtree(key: _pageKeys[_index], child: pages[_index]);
    final languageIcon = lang == L.es ? Ph.translate : Ph.globe;
    void toggleLanguage() =>
        ref.read(languageProvider.notifier).set(lang == L.es ? L.en : L.es);
    void logout() => ref.read(authProvider.notifier).logout();

    if (desktop) {
      return Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Sidebar(
              destinations: destinations,
              selected: _index,
              onSelect: (i) => setState(() => _index = i),
              footer: [
                _SidebarItem(
                  icon: languageIcon,
                  label: lang == L.es ? 'English' : 'Español',
                  onTap: toggleLanguage,
                ),
                _SidebarItem(
                  icon: Ph.signOut,
                  label: L.t('logout'),
                  tooltip: userId,
                  onTap: logout,
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              height: 52,
              errorBuilder: (_, _, _) =>
                  const Icon(Ph.bread, color: BakeryTheme.terracotta),
            ),
            const SizedBox(width: 8),
            Text(
              L.t('appTitle'),
              style: const TextStyle(fontSize: 20, color: BakeryTheme.coal),
            ),
          ],
        ),
        actions: [
          if (isManager)
            IconButton(
              tooltip: L.t('settings'),
              icon: const Icon(Ph.gear),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
            ),
          IconButton(
            tooltip: L.t('language'),
            icon: Icon(languageIcon),
            onPressed: toggleLanguage,
          ),
          IconButton(
            tooltip: userId ?? '',
            icon: const Icon(Ph.signOut),
            onPressed: logout,
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: [
          for (final (icon, label) in destinations)
            BottomNavigationBarItem(icon: Icon(icon), label: label),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final List<(IconData, String)> destinations;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<Widget> footer;

  const _Sidebar({
    required this.destinations,
    required this.selected,
    required this.onSelect,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: SizedBox(
        width: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(color: BakeryTheme.coal, height: 66),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Image.asset(
                      'assets/logo.png',
                      height: 100,
                      errorBuilder: (_, _, _) =>
                          const Icon(Ph.bread, color: BakeryTheme.terracotta),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    _SidebarItem(
                      icon: destinations[i].$1,
                      label: destinations[i].$2,
                      selected: i == selected,
                      onTap: () => onSelect(i),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...footer,
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final item = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedColor: BakeryTheme.terracottaDark,
        selectedTileColor: BakeryTheme.crust,
        iconColor: BakeryTheme.brownSoft,
        textColor: BakeryTheme.brown,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(icon, size: 20),
        title: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        onTap: onTap,
      ),
    );
    final tip = tooltip;
    return tip == null ? item : Tooltip(message: tip, child: item);
  }
}
