import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eme_app_circles_finance/l10n/strings.dart';
import 'package:eme_app_circles_finance/screens/login_screen.dart';
import 'package:eme_app_circles_finance/theme/bakery_theme.dart';

/// Signed-out auth state that never touches the network or key store.
class _SignedOut extends AuthNotifier {
  _SignedOut()
    : super(authService: AuthService(baseUrl: 'https://circles.eme.world'));
  @override
  Future<void> checkAuthSession() async {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

void main() {
  testWidgets('login screen renders at phone size', (tester) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => _SignedOut())],
        child: MaterialApp(
          theme: BakeryTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(L.t('loginTitle')), findsOneWidget);
    expect(find.text(L.t('sendCode')), findsOneWidget);
  });

  test('bilingual labels resolve in both languages', () {
    L.lang = L.es;
    expect(L.t('newExpense'), 'Nuevo gasto');
    L.lang = L.en;
    expect(L.t('newExpense'), 'New expense');
    L.lang = L.es;
  });
}
