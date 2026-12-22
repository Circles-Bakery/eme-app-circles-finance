import 'package:flutter_test/flutter_test.dart';
import 'package:eme_app_circles_finance/models/models.dart';

void main() {
  group('list-type field parsing', () {
    // The search API returns list-type fields as {'id': .., 'name': ..}
    // maps (or lists containing that map), not plain strings.
    test('Expense.fromMap extracts ids from dict-shaped list fields', () {
      final e = Expense.fromMap('abc', {
        'date': '2026-12-16',
        'location': {'id': 'panna', 'name': 'Panna'},
        'category': [
          {'id': 'ingredients', 'name': 'Ingredients'}
        ],
        'paymentmethod': {'id': 'cash', 'name': 'Cash'},
        'expensesource': {'id': 'csvimport', 'name': 'CSV import'},
        'amount': 123.5,
      });
      expect(e.location, 'panna');
      expect(e.category, 'ingredients');
      expect(e.paymentMethod, 'cash');
      expect(e.expensesource, 'csvimport');
    });

    test('Expense.fromMap tolerates plain string values', () {
      final e = Expense.fromMap('abc', {
        'location': 'main',
        'category': 'packaging',
        'paymentmethod': 'card',
        'expensesource': 'manual',
      });
      expect(e.location, 'main');
      expect(e.category, 'packaging');
      expect(e.paymentMethod, 'card');
      expect(e.expensesource, 'manual');
    });

    test('InventoryMove.fromMap extracts movetype id', () {
      final mv = InventoryMove.fromMap('m1', {
        'item': 'item1',
        'date': '2026-12-16',
        'location': {'id': 'main', 'name': 'Main Bakery'},
        'quantitychange': -2,
        'movetype': {'id': 'production', 'name': 'Production'},
      });
      expect(mv.moveType, 'production');
      expect(mv.location, 'main');
      expect(mv.quantityChange, -2);
    });

    test('InventoryMove.fromMap defaults empty movetype to adjustment', () {
      final mv = InventoryMove.fromMap('m2', {'item': 'i'});
      expect(mv.moveType, 'adjustment');
      expect(mv.location, 'main');
    });

    test('Loss.fromMap extracts reason id', () {
      final l = Loss.fromMap('l1', {
        'reason': {'id': 'expired', 'name': 'Expired'},
        'location': {'id': 'panna', 'name': 'Panna'},
      });
      expect(l.reason, 'expired');
      expect(l.location, 'panna');
    });
  });

  group('server date format', () {
    // The server silently drops fractional seconds without a zone
    // designator and stores UTC instants with a Z exactly, so toMap()
    // must emit yyyy-MM-ddTHH:mm:ss.mmmZ (3-digit millis, trailing Z).
    test('serverDate emits UTC with exactly 3-digit millis and Z', () {
      expect(serverDate(DateTime.utc(2026, 12, 22, 8, 30, 0, 123)),
          '2026-12-22T08:30:00.123Z');
      expect(serverDate(DateTime.utc(2026, 1, 5, 0, 0, 0, 0)),
          '2026-01-05T00:00:00.000Z');
      expect(serverDate(DateTime.utc(2026, 12, 22, 23, 59, 59, 999)),
          '2026-12-22T23:59:59.999Z');
    });

    test('serverDate converts local instants to UTC', () {
      final local = DateTime(2026, 12, 22, 8, 30);
      expect(serverDate(local), serverDate(local.toUtc()));
      expect(serverDate(local),
          matches(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$'));
    });

    test('Expense.toMap round-trips a stored instant with time', () {
      final e = Expense.fromMap('abc', {
        'date': '2026-12-22T08:30:00.123Z',
        'amount': 42.5,
      });
      expect(e.toMap()['date'], '2026-12-22T08:30:00.123Z');
    });

    test('_date keeps the time of day from a stored instant', () {
      final e = Expense.fromMap('abc', {
        'date': '2026-12-22T08:30:45.500Z',
      });
      expect(e.date!.toUtc(), DateTime.utc(2026, 12, 22, 8, 30, 45, 500));
    });

    test('legacy date-only values still parse', () {
      final e = Expense.fromMap('abc', {'date': '2026-12-16'});
      expect(e.date, isNotNull);
      expect(e.date!.year, 2026);
      expect(e.date!.month, 12);
      expect(e.date!.day, 16);
    });
  });
}
