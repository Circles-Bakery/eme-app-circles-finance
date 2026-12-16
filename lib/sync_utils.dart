/// Pure-Dart helpers for Loyverse sales CSV sync (unit-testable on the VM).
///
/// No Flutter imports: the sync screen delegates all parsing here.
library;

import 'l10n/strings.dart';

/// Canonical `yyyy-MM-dd` day key for upsert matching.
String saleDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Parses a money/number cell from a Loyverse export.
///
/// Strips currency symbols and thousand separators. A comma is treated as
/// the decimal separator only when no dot is present (MX style); otherwise
/// commas are thousand separators and removed.
double? parseSaleAmount(String s) {
  if (s.isEmpty) return null;
  var cleaned = s.replaceAll(RegExp(r'[^0-9.,-]'), '');
  if (cleaned.isEmpty) return null;
  if (cleaned.contains(',') && !cleaned.contains('.')) {
    cleaned = cleaned.replaceAll(',', '.');
  } else {
    cleaned = cleaned.replaceAll(',', '');
  }
  return double.tryParse(cleaned);
}

/// Parses the date formats Loyverse exports use.
///
/// Supports `yyyy-MM-dd` (optionally with time) and `d/M/yyyy`, `M/d/yyyy`,
/// `d-M-yyyy` (optionally with time). When day/month are ambiguous (both
/// <= 12) the US month-first convention — Loyverse's default — wins.
DateTime? parseSaleDate(String s) {
  if (s.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
  if (iso != null) {
    return DateTime(int.parse(iso.group(1)!), int.parse(iso.group(2)!),
        int.parse(iso.group(3)!));
  }
  final slash =
      RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})').firstMatch(s);
  if (slash != null) {
    final a = int.parse(slash.group(1)!);
    final b = int.parse(slash.group(2)!);
    final y = int.parse(slash.group(3)!);
    if (a > 12) return DateTime(y, b, a); // must be day-first
    if (b > 12) return DateTime(y, a, b); // must be month-first
    return DateTime(y, a, b); // ambiguous: US month-first
  }
  return null;
}

/// Maps a free-text location cell to a known location id, else 'main'.
String mapSaleLocation(String value) {
  if (value.isEmpty) return 'main';
  final v = value.toLowerCase();
  for (final entry in Labels.location.entries) {
    if (entry.key == v) return entry.key;
    for (final label in entry.value.values) {
      if (label.toLowerCase() == v) return entry.key;
    }
  }
  return 'main';
}
