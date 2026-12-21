import 'package:eme_app_circles_finance/csv_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseCsvLine', () {
    test('simple comma split', () {
      expect(parseCsvLine('a,b,c'), ['a', 'b', 'c']);
    });

    test('quoted fields with commas', () {
      expect(parseCsvLine('"La, Pueblo",625.39,cash'),
          ['La, Pueblo', '625.39', 'cash']);
    });

    test('escaped quotes inside quoted field', () {
      expect(parseCsvLine('"say ""hi""",x'), ['say "hi"', 'x']);
    });

    test('empty fields preserved', () {
      expect(parseCsvLine('a,,c'), ['a', '', 'c']);
    });
  });

  group('parseCsv', () {
    test('headers + rows', () {
      final r = parseCsv('date,amount\n2026-12-01,100\n2026-12-02,200');
      expect(r.headers, ['date', 'amount']);
      expect(r.rows, [
        ['2026-12-01', '100'],
        ['2026-12-02', '200'],
      ]);
    });

    test('CRLF and blank lines handled', () {
      final r = parseCsv('a,b\r\n1,2\r\n\r\n3,4\r\n');
      expect(r.rows, [
        ['1', '2'],
        ['3', '4'],
      ]);
    });

    test('short rows padded', () {
      final r = parseCsv('a,b,c\n1');
      expect(r.rows, [
        ['1', '', '']
      ]);
    });

    test('empty input', () {
      final r = parseCsv('');
      expect(r.headers, isEmpty);
      expect(r.rows, isEmpty);
    });
  });

  group('csvEscape', () {
    test('plain value untouched', () {
      expect(csvEscape('hello'), 'hello');
    });

    test('comma quoted', () {
      expect(csvEscape('a,b'), '"a,b"');
    });

    test('quotes doubled', () {
      expect(csvEscape('say "hi"'), '"say ""hi"""');
    });
  });

  group('buildQuickBooksCsv', () {
    test('header row and one data row', () {
      final csv = buildQuickBooksCsv([
        {
          'date': DateTime(2026, 12, 16),
          'amount': 625.4,
          'category': 'Ingredientes',
          'vendor': 'La Pueblo',
          'notes': 'compra, grande',
          'currency': 'MXN',
        },
      ]);
      final lines = csv.split('\n');
      expect(lines.first, 'Expense Date,Account,Amount,Currency,Vendor,Memo');
      expect(lines[1],
          '2026-12-16,Ingredientes,625.40,MXN,La Pueblo,"compra, grande"');
    });

    test('zero-padded date', () {
      final csv = buildQuickBooksCsv([
        {
          'date': DateTime(2026, 1, 5),
          'amount': 1,
          'category': 'x',
          'vendor': '',
          'notes': '',
        },
      ]);
      expect(csv.split('\n')[1], '2026-01-05,x,1.00,GTQ,,');
    });

    test('ISO string date truncated to calendar day', () {
      final csv = buildQuickBooksCsv([
        {
          'date': '2026-12-01T05:00:00.000Z',
          'amount': 2,
          'category': 'x',
          'vendor': '',
          'notes': '',
        },
      ]);
      expect(csv.split('\n')[1], '2026-12-01,x,2.00,GTQ,,');
    });
  });
}
