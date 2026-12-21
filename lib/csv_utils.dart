/// CSV parsing + QuickBooks expense export helpers.
///
/// Pure Dart (no Flutter imports) so it can be unit tested on the VM.
library;

/// Splits one CSV line, honoring double-quoted fields ("" escapes a quote).
List<String> parseCsvLine(String line) {
  final out = <String>[];
  final buf = StringBuffer();
  var inQuotes = false;
  var i = 0;
  while (i < line.length) {
    final c = line[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
      } else {
        buf.write(c);
      }
    } else {
      if (c == '"') {
        inQuotes = true;
      } else if (c == ',') {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(c);
      }
    }
    i++;
  }
  out.add(buf.toString());
  return out;
}

/// Parses CSV text into a header row + data rows (each row aligned to the
/// header length; short rows are padded with empty strings).
({List<String> headers, List<List<String>> rows}) parseCsv(String text) {
  // Normalize line endings; skip blank lines.
  final lines = text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) return (headers: [], rows: []);
  final headers =
      parseCsvLine(lines.first).map((h) => h.trim()).toList(growable: false);
  final rows = <List<String>>[];
  for (final line in lines.skip(1)) {
    final cells = parseCsvLine(line);
    while (cells.length < headers.length) {
      cells.add('');
    }
    rows.add(cells);
  }
  return (headers: headers, rows: rows);
}

/// Escapes one value for CSV output (QuickBooks-compatible quoting).
String csvEscape(String v) {
  if (v.contains(RegExp('[",\n]'))) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

/// Builds a QuickBooks-style expense CSV from expense rows.
///
/// [rows] must each contain at least: date (DateTime), amount (num),
/// category (String label), vendor (String), notes (String), currency
/// (String). Column order follows a generic QuickBooks expense import
/// layout so the file can be re-imported after a one-time column mapping.
String buildQuickBooksCsv(
  List<Map<String, dynamic>> rows, {
  String currency = 'GTQ',
}) {
  final header = <String>[
    'Expense Date',
    'Account',
    'Amount',
    'Currency',
    'Vendor',
    'Memo',
  ];
  final lines = <String>[header.map(csvEscape).join(',')];
  for (final r in rows) {
    final date = r['date'];
    String dateStr;
    if (date is DateTime) {
      dateStr = '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    } else {
      // Server returns date-only values as UTC instants; the first 10
      // chars are the calendar day.
      dateStr = date?.toString() ?? '';
      final t = dateStr.indexOf('T');
      if (t == 10) dateStr = dateStr.substring(0, 10);
    }
    final amount = r['amount'];
    final amountStr = amount is num ? amount.toStringAsFixed(2) : '$amount';
    lines.add([
      dateStr,
      r['category']?.toString() ?? '',
      amountStr,
      r['currency']?.toString() ?? currency,
      r['vendor']?.toString() ?? '',
      r['notes']?.toString() ?? '',
    ].map(csvEscape).join(','));
  }
  return lines.join('\n');
}
