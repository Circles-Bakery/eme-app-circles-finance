import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:eme_app_circles_finance/api/mediadb_api.dart';
import 'package:eme_app_circles_finance/l10n/strings.dart';
import 'package:eme_app_circles_finance/screens/expense_screen.dart';
import 'package:eme_app_circles_finance/state/app_state.dart';

/// One saved expense at [location]; list lookups return nothing.
class _Api implements MediaDbApi {
  _Api(this.location);
  final String location;

  @override
  Future<SearchPage> search(String searchType,
      {List<Map<String, dynamic>> terms = const [],
      int page = 1,
      int hitsPerPage = 50,
      String? sortBy}) async {
    final rows = <Map<String, dynamic>>[
      if (searchType == 'cbexpense')
        {
          'id': '1',
          'date': '2026-12-01',
          'location': location,
          'amount': 10,
          'category': 'other',
          'vendor': 'Acme',
          'paymentmethod': 'cash',
        },
    ];
    return SearchPage(totalHits: rows.length, results: rows);
  }

  @override
  Future<List<ListValue>> loadList(String listId) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  for (final location in ['kiosk', 'retired-site']) {
    testWidgets('edit form opens for location $location', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ProviderScope(
        overrides: [apiProvider.overrideWithValue(_Api(location))],
        child: MaterialApp(
          // The test font is far wider than the real one; shrink it so
          // dropdown labels do not overflow.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(0.6)),
            child: child!,
          ),
          home: const ExpenseScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acme'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text(L.t('editExpense')), findsOneWidget);
    });
  }
}
