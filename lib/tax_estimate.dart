// Pure-Dart estimates of upcoming SAT obligations for the two Guatemalan
// registration regimes the app tracks (unit-testable on the VM).
//
// Facts encoded here (SAT, Dec 2026):
// - Régimen opcional simplificado: monthly ISR on gross income (SAT-1311,
//   5% on the first Q30,000, 7% above) + monthly IVA (SAT-2237).
// - Régimen sobre las utilidades: quarterly ISR on profit (SAT-1361, 25%)
//   + monthly IVA (SAT-2237). The annual return SAT-1411 (Jan 1 - Mar 31)
//   is not estimated; it depends on the full year.
//
// Everything here is an estimate from the app's own sales data, never tax
// advice.

/// One estimated obligation line for the dashboard taxes card.
class TaxEstimate {
  final String taxType; // cbtaxtype id: iva | isr
  final String period; // fiscal period, e.g. "2026-11"
  final String form; // SAT form code, e.g. "SAT-2237"
  final double amount; // estimated amount in GTQ
  final DateTime dueDate; // SAT filing deadline (last business day)

  const TaxEstimate({
    required this.taxType,
    required this.period,
    required this.form,
    required this.amount,
    required this.dueDate,
  });
}

/// Last calendar day of [month] (1-based), as a DateTime.
DateTime lastDayOfMonth(int year, int month) =>
    DateTime(year, month + 1, 0);

/// SAT deadlines fall on the last business day of the month: step back from
/// the last calendar day over weekend days.
DateTime satDeadline(int year, int month) {
  var d = lastDayOfMonth(year, month);
  while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

/// "yyyy-MM" period key of [d].
String periodKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Fiscal quarter (1-4) of [d].
int quarterOf(DateTime d) => ((d.month - 1) / 3).floor() + 1;

/// IVA for a month: the sales' own tax amounts when present, else a 12%
/// proxy on net sales (Guatemalan IVA rate; mirrors the forecast card).
double estimateIva({required double recordedTax, required double netSales}) {
  if (recordedTax > 0) return recordedTax;
  return netSales <= 0 ? 0 : netSales * 0.12;
}

/// Régimen opcional simplificado ISR: 5% on income up to Q30,000, 7% above.
/// [income] is the month's net sales as a gross-income proxy.
double estimateIsrSimplificado(double income) {
  if (income <= 0) return 0;
  final low = income <= 30000 ? income * 0.05 : 30000 * 0.05;
  final high = income > 30000 ? (income - 30000) * 0.07 : 0.0;
  return low + high;
}

/// Régimen sobre las utilidades ISR: 25% of the quarter's profit.
double estimateIsrUtilidades(double profit) => profit <= 0 ? 0 : profit * 0.25;

/// The obligations still to file for [regime], estimated from the current
/// period's sales. [month] anchors "now"; [salesTaxAmount]/[salesNet] are the
/// period's sales totals and [periodProfit] the period's net profit.
///
/// Already-recorded (cbtax) rows for the same period are the caller's job to
/// skip; this function only produces the raw estimates.
List<TaxEstimate> estimateUpcoming({
  required String regime, // 'simplificado' | 'trimestral'
  required DateTime month, // reference "now"
  required double salesTaxAmount,
  required double salesNet,
  required double periodProfit,
}) {
  final out = <TaxEstimate>[];
  final ivaPeriod = periodKey(month);
  final ivaDue = satDeadline(
    month.month == 12 ? month.year + 1 : month.year,
    month.month == 12 ? 1 : month.month + 1,
  );

  // Monthly IVA applies to both regimes.
  final iva = estimateIva(recordedTax: salesTaxAmount, netSales: salesNet);
  if (iva > 0) {
    out.add(TaxEstimate(
      taxType: 'iva',
      period: ivaPeriod,
      form: 'SAT-2237',
      amount: iva,
      dueDate: ivaDue,
    ));
  }

  if (regime == 'simplificado') {
    // Monthly ISR on gross income (net sales as proxy).
    final isr = estimateIsrSimplificado(salesNet);
    if (isr > 0) {
      out.add(TaxEstimate(
        taxType: 'isr',
        period: ivaPeriod,
        form: 'SAT-1311',
        amount: isr,
        dueDate: ivaDue,
      ));
    }
  } else {
    // Quarterly ISR on profit, due the last business day after the quarter.
    final q = quarterOf(month);
    final qEndMonth = q * 3;
    final qEndYear = month.year;
    final isr = estimateIsrUtilidades(periodProfit);
    if (isr > 0) {
      out.add(TaxEstimate(
        taxType: 'isr',
        period: '$qEndYear-Q$q',
        form: 'SAT-1361',
        amount: isr,
        dueDate: satDeadline(
          qEndMonth == 12 ? qEndYear + 1 : qEndYear,
          qEndMonth == 12 ? 1 : qEndMonth + 1,
        ),
      ));
    }
  }
  return out;
}
