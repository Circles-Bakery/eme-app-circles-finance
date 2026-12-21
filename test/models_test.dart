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
}
