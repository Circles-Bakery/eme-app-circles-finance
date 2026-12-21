import 'package:flutter_test/flutter_test.dart';
import 'package:eme_app_circles_finance/tax_estimate.dart';

void main() {
  group('satDeadline', () {
    test('stays on the last day when it is a weekday', () {
      // 2026-11-30 is a Monday.
      expect(satDeadline(2026, 11), DateTime(2026, 11, 30));
    });

    test('steps back over a weekend', () {
      // 2026-12-31 is a Thursday; 2027-01-31 is a Sunday -> Jan 29 (Friday).
      expect(satDeadline(2027, 1), DateTime(2027, 1, 29));
    });
  });

  group('periodKey / quarterOf', () {
    test('formats yyyy-MM', () {
      expect(periodKey(DateTime(2026, 11, 5)), '2026-11');
      expect(periodKey(DateTime(2026, 3, 5)), '2026-03');
    });

    test('maps months to quarters', () {
      expect(quarterOf(DateTime(2026, 1, 1)), 1);
      expect(quarterOf(DateTime(2026, 4, 1)), 2);
      expect(quarterOf(DateTime(2026, 7, 1)), 3);
      expect(quarterOf(DateTime(2026, 12, 31)), 4);
    });
  });

  group('estimateIva', () {
    test('uses recorded sales tax when present', () {
      expect(estimateIva(recordedTax: 1234, netSales: 99999), 1234);
    });

    test('falls back to a 16% proxy on net sales', () {
      expect(estimateIva(recordedTax: 0, netSales: 10000),
          closeTo(1600, 0.01));
    });

    test('zero when there are no sales', () {
      expect(estimateIva(recordedTax: 0, netSales: 0), 0);
    });
  });

  group('estimateIsrSimplificado', () {
    test('5% below the Q30,000 threshold', () {
      expect(estimateIsrSimplificado(10000), closeTo(500, 0.01));
    });

    test('5% on the first Q30,000 and 7% above', () {
      // 30000*0.05 + 20000*0.07 = 1500 + 1400 = 2900
      expect(estimateIsrSimplificado(50000), closeTo(2900, 0.01));
    });

    test('zero on no income', () {
      expect(estimateIsrSimplificado(0), 0);
    });
  });

  group('estimateIsrUtilidades', () {
    test('25% of profit', () {
      expect(estimateIsrUtilidades(8000), closeTo(2000, 0.01));
    });

    test('zero on no profit', () {
      expect(estimateIsrUtilidades(-500), 0);
    });
  });

  group('estimateUpcoming', () {
    final month = DateTime(2026, 11, 15);

    test('simplificado: monthly IVA + monthly ISR', () {
      final out = estimateUpcoming(
        regime: 'simplificado',
        month: month,
        salesTaxAmount: 0,
        salesNet: 20000,
        periodProfit: 5000,
      );
      expect(out.length, 2);
      final iva = out.firstWhere((e) => e.taxType == 'iva');
      final isr = out.firstWhere((e) => e.taxType == 'isr');
      expect(iva.form, 'SAT-2237');
      expect(iva.period, '2026-11');
      expect(iva.amount, closeTo(3200, 0.01)); // 16% of 20000
      expect(isr.form, 'SAT-1311');
      expect(isr.amount, closeTo(1000, 0.01)); // 5% of 20000
      // Both due the last business day of December (Dec 31 2026 is a Thursday).
      expect(iva.dueDate, DateTime(2026, 12, 31));
      expect(isr.dueDate, DateTime(2026, 12, 31));
    });

    test('trimestral: monthly IVA + quarterly ISR on profit', () {
      final out = estimateUpcoming(
        regime: 'trimestral',
        month: month,
        salesTaxAmount: 800,
        salesNet: 20000,
        periodProfit: 4000,
      );
      expect(out.length, 2);
      final iva = out.firstWhere((e) => e.taxType == 'iva');
      final isr = out.firstWhere((e) => e.taxType == 'isr');
      expect(iva.amount, 800); // recorded sales tax wins
      expect(isr.form, 'SAT-1361');
      expect(isr.period, '2026-Q4');
      expect(isr.amount, closeTo(1000, 0.01)); // 25% of 4000
      // Q4 ends Dec 31; deadline the last business day after the quarter.
      expect(isr.dueDate, DateTime(2027, 1, 29));
    });

    test('no obligations when there are no sales', () {
      final out = estimateUpcoming(
        regime: 'simplificado',
        month: month,
        salesTaxAmount: 0,
        salesNet: 0,
        periodProfit: 0,
      );
      expect(out, isEmpty);
    });
  });
}