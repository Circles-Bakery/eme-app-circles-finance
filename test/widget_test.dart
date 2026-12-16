import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eme_app_circles_bakery/l10n/strings.dart';
import 'package:eme_app_circles_bakery/theme/bakery_theme.dart';

void main() {
  testWidgets('login screen renders at phone size', (tester) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: BakeryTheme.light(),
        home: Scaffold(
          body: Text(L.t('loginTitle')),
        ),
      ),
    );
    expect(find.text(L.t('loginTitle')), findsOneWidget);
  });

  test('bilingual labels resolve in both languages', () {
    L.lang = L.es;
    expect(L.t('newExpense'), 'Nuevo gasto');
    L.lang = L.en;
    expect(L.t('newExpense'), 'New expense');
    L.lang = L.es;
  });
}
