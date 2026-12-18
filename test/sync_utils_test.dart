import 'package:eme_app_circles_finance/sync_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('saleDayKey', () {
    test('zero-pads', () {
      expect(saleDayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(saleDayKey(DateTime(2026, 12, 16)), '2026-12-16');
    });
  });

  group('parseSaleAmount', () {
    test('plain number', () {
      expect(parseSaleAmount('1234.56'), 1234.56);
    });

    test('currency symbols stripped', () {
      expect(parseSaleAmount(r'$1,234.56'), 1234.56);
      expect(parseSaleAmount('MX\$ 950.00'), 950.00);
    });

    test('thousand separators removed when dot present', () {
      expect(parseSaleAmount('1,234,567.89'), 1234567.89);
    });

    test('comma as decimal separator when no dot', () {
      expect(parseSaleAmount('625,39'), 625.39);
    });

    test('empty and garbage', () {
      expect(parseSaleAmount(''), isNull);
      expect(parseSaleAmount('abc'), isNull);
      expect(parseSaleAmount('-'), isNull);
    });

    test('negative amount', () {
      expect(parseSaleAmount('-45.10'), -45.10);
    });
  });

  group('parseSaleDate', () {
    test('ISO date', () {
      expect(parseSaleDate('2026-12-01'), DateTime(2026, 12, 1));
    });

    test('ISO date with time', () {
      expect(parseSaleDate('2026-12-01T14:30:00'), DateTime(2026, 12, 1));
      expect(parseSaleDate('2026-12-01 14:30:00'), DateTime(2026, 12, 1));
    });

    test('US month-first (Loyverse default)', () {
      expect(parseSaleDate('12/01/2026'), DateTime(2026, 12, 1));
      expect(parseSaleDate('1/15/2026 09:00'), DateTime(2026, 1, 15));
    });

    test('unambiguous day-first', () {
      expect(parseSaleDate('25/12/2026'), DateTime(2026, 12, 25));
    });

    test('unambiguous month-first', () {
      expect(parseSaleDate('13/01/2026'), DateTime(2026, 1, 13));
    });

    test('dash-separated', () {
      expect(parseSaleDate('25-12-2026'), DateTime(2026, 12, 25));
    });

    test('empty and garbage', () {
      expect(parseSaleDate(''), isNull);
      expect(parseSaleDate('yesterday'), isNull);
    });
  });

  group('mapSaleLocation', () {
    test('empty defaults to main', () {
      expect(mapSaleLocation(''), 'main');
    });

    test('exact ids', () {
      expect(mapSaleLocation('main'), 'main');
      expect(mapSaleLocation('panna'), 'panna');
    });

    test('labels in both languages', () {
      expect(mapSaleLocation('Panna'), 'panna');
      expect(mapSaleLocation('MAIN BAKERY'), 'main');
    });

    test('unknown defaults to main', () {
      expect(mapSaleLocation('Nowhere'), 'main');
    });
  });
}
