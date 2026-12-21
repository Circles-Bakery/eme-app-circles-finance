import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/mediadb_api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../tax_estimate.dart';
import '../tax_regime_store.dart';
import '../theme/bakery_theme.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

/// Cash & operations dashboard: KPIs vs previous period, revenue vs expenses,
/// category / vendor / location / loss breakdowns, and alerts.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

enum _Range { today, last7, last30, custom }

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _Range _range = _Range.last30;
  String _location = ''; // '' = all locations
  DateTime? _customFrom;
  DateTime? _customTo;

  bool _loading = true;
  String? _error;

  // Current period
  List<Expense> _expenses = [];
  List<Sale> _sales = [];
  List<Loss> _losses = [];
  // Previous period (same length, immediately before)
  List<Expense> _prevExpenses = [];
  List<Sale> _prevSales = [];
  List<Loss> _prevLosses = [];
  // Trailing 30 days (fixed window, independent of the selected range) used
  // for the run-rate forecast, plus inventory items for the low-stock alert.
  List<Sale> _fcSales = [];
  List<Expense> _fcExpenses = [];
  List<InventoryItem> _invItems = [];
  // SAT taxes: recorded obligations (cbtax) and the registration regime
  // driving the estimates on the taxes card.
  List<Tax> _taxes = [];
  String _regime = loadTaxRegime();
  bool _taxBusy = false;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  ({DateTime from, DateTime to}) _currentRange() {
    final today = _today;
    switch (_range) {
      case _Range.today:
        return (from: today, to: today);
      case _Range.last7:
        return (from: today.subtract(const Duration(days: 6)), to: today);
      case _Range.last30:
        return (from: today.subtract(const Duration(days: 29)), to: today);
      case _Range.custom:
        return (
          from: _customFrom ?? today.subtract(const Duration(days: 29)),
          to: _customTo ?? today,
        );
    }
  }

  ({DateTime from, DateTime to}) _previousRange() {
    final cur = _currentRange();
    final days = cur.to.difference(cur.from).inDays + 1;
    return (
      from: cur.from.subtract(Duration(days: days)),
      to: cur.from.subtract(const Duration(days: 1)),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final cur = _currentRange();
      final prev = _previousRange();

      Future<List<T>> _fetch<T>(
        String table,
        DateTime from,
        DateTime to,
        T Function(String, Map<String, dynamic>) parse,
      ) async {
        // NOTE: one betweendates term, not afterdate+beforedate. The server's
        // JsonUtil.parseQuery keys term values by field name only, so two
        // terms on the same field collide and the last value wins (server
        // bug). betweendates carries its bounds in date.after / date.before.
        final terms = <Map<String, dynamic>>[
          {
            'field': 'date',
            'operation': 'betweendates',
            'after': _ymd(from),
            'before': _ymd(to),
          },
        ];
        if (_location.isNotEmpty) {
          terms.add({
            'field': 'location',
            'operation': 'exact',
            'value': _location,
          });
        }
        final page = await api.search(table,
            terms: terms, hitsPerPage: 1000);
        return page.results
            .map((m) => parse(m['id'].toString(), m))
            .toList();
      }

      final today = _today;
      final fcFrom = today.subtract(const Duration(days: 29));
      final results = await Future.wait([
        _fetch<Expense>('cbexpense', cur.from, cur.to, Expense.fromMap),
        _fetch<Sale>('cbsale', cur.from, cur.to, Sale.fromMap),
        _fetch<Loss>('cbloss', cur.from, cur.to, Loss.fromMap),
        _fetch<Expense>('cbexpense', prev.from, prev.to, Expense.fromMap),
        _fetch<Sale>('cbsale', prev.from, prev.to, Sale.fromMap),
        _fetch<Loss>('cbloss', prev.from, prev.to, Loss.fromMap),
        // Forecast run-rate window: fixed trailing 30 days.
        _fetch<Sale>('cbsale', fcFrom, today, Sale.fromMap),
        _fetch<Expense>('cbexpense', fcFrom, today, Expense.fromMap),
        // Inventory (no date field; wildcard id term for all rows).
        api.search('cbinventoryitem',
            terms: const [
              {'field': 'id', 'operation': 'matches', 'value': '*'}
            ],
            hitsPerPage: 1000),
        // Recorded SAT taxes (all rows; the card filters by period itself).
        api.search('cbtax',
            terms: const [
              {'field': 'id', 'operation': 'matches', 'value': '*'}
            ],
            hitsPerPage: 1000),
      ]);

      if (!mounted) return;
      setState(() {
        _expenses = results[0] as List<Expense>;
        _sales = results[1] as List<Sale>;
        _losses = results[2] as List<Loss>;
        _prevExpenses = results[3] as List<Expense>;
        _prevSales = results[4] as List<Sale>;
        _prevLosses = results[5] as List<Loss>;
        _fcSales = results[6] as List<Sale>;
        _fcExpenses = results[7] as List<Expense>;
        _invItems = (results[8] as SearchPage)
            .results
            .map((m) => InventoryItem.fromMap(m['id'].toString(), m))
            .toList();
        _taxes = (results[9] as SearchPage)
            .results
            .map((m) => Tax.fromMap(m['id'].toString(), m))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ------------------------------------------------------------- aggregations

  double _revenueOf(List<Sale> sales) =>
      sales.fold(0.0, (s, e) => s + e.netAmount);

  double _expenseOf(List<Expense> expenses) =>
      expenses.fold(0.0, (s, e) => s + e.amount);

  double _lossOf(List<Loss> losses) =>
      losses.fold(0.0, (s, e) => s + e.estimatedValue);

  /// Daily buckets across the current range for the revenue-vs-expenses chart.
  List<_DayBucket> _dailyBuckets() {
    final cur = _currentRange();
    final days = cur.to.difference(cur.from).inDays + 1;
    final buckets = <_DayBucket>[];
    for (var i = 0; i < days; i++) {
      final d = cur.from.add(Duration(days: i));
      buckets.add(_DayBucket(date: d));
    }
    for (final s in _sales) {
      final i = _localDayIndex(s.date, cur.from);
      if (i >= 0 && i < buckets.length) buckets[i].revenue += s.netAmount;
    }
    for (final e in _expenses) {
      final i = _localDayIndex(e.date, cur.from);
      if (i >= 0 && i < buckets.length) buckets[i].expenses += e.amount;
    }
    return buckets;
  }

  /// Index of [d]'s local calendar day within the range starting [from].
  /// Server dates come back as UTC instants (e.g. 2026-12-16T05:00:00.000Z),
  /// so compare calendar days in the device's local time, not raw milliseconds.
  int _localDayIndex(DateTime d, DateTime from) {
    final l = d.toLocal();
    final day = DateTime(l.year, l.month, l.day);
    final start = DateTime(from.year, from.month, from.day);
    return day.difference(start).inDays;
  }

  Map<String, double> _byCategory() {
    final m = <String, double>{};
    for (final e in _expenses) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m;
  }

  /// Top vendors by total spend. SAT is excluded: tax payments live in the
  /// taxes card (cbtax), not among vendors.
  List<(String, double)> _topVendors({int limit = 10}) {
    final m = <String, double>{};
    for (final e in _expenses) {
      final v = e.vendor.trim();
      if (v.isEmpty) continue;
      if (v.toUpperCase() == 'SAT') continue;
      m[v] = (m[v] ?? 0) + e.amount;
    }
    final entries = m.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(limit).map((e) => (e.key, e.value)).toList();
  }

  /// Per-location revenue / expenses / net.
  List<_LocationStat> _locationStats() {
    final locations = <String>{'main', 'panna', 'tzununa', 'kiosk'};
    final stats = <_LocationStat>[];
    for (final loc in locations) {
      final rev = _sales
          .where((s) => s.location == loc)
          .fold(0.0, (s, e) => s + e.netAmount);
      final exp = _expenses
          .where((e) => e.location == loc)
          .fold(0.0, (s, e) => s + e.amount);
      final loss = _losses
          .where((l) => l.location == loc)
          .fold(0.0, (s, e) => s + e.estimatedValue);
      if (rev == 0 && exp == 0 && loss == 0) continue;
      stats.add(_LocationStat(
        location: loc,
        revenue: rev,
        expenses: exp,
        losses: loss,
      ));
    }
    stats.sort((a, b) => b.net.compareTo(a.net));
    return stats;
  }

  Map<String, double> _lossesByReason() {
    final m = <String, double>{};
    for (final l in _losses) {
      m[l.reason] = (m[l.reason] ?? 0) + l.estimatedValue;
    }
    return m;
  }

  // ------------------------------------------------------------------- alerts

  List<_Alert> _alerts() {
    final out = <_Alert>[];
    final petty = _expenses.where((e) => e.isPettyCash && e.needsReview).length;
    if (petty > 0) {
      out.add(_Alert(
        icon: Ph.clockCountdown,
        color: BakeryTheme.amber,
        text: L.t('alertPetty'),
        count: petty,
      ));
    }
    final noReceipt =
        _expenses.where((e) => !e.hasInvoice && e.receipt.isEmpty).length;
    if (noReceipt > 0) {
      out.add(_Alert(
        icon: Ph.receipt,
        color: BakeryTheme.amber,
        text: L.t('alertNoReceipt'),
        count: noReceipt,
      ));
    }
    // Category spike: a category with no sales history but > 40% of period spend.
    final byCat = _byCategory();
    final totalExp = _expenseOf(_expenses);
    if (totalExp > 0) {
      for (final e in byCat.entries) {
        if (e.value > totalExp * 0.4 && _expenses.length >= 5) {
          out.add(_Alert(
            icon: Ph.trendUp,
            color: BakeryTheme.red,
            text: '${L.t('alertSpike')}: '
                '${Labels.pick(Labels.category, e.key)}',
            count: 0,
          ));
          break;
        }
      }
    }
    for (final s in _locationStats()) {
      if (s.net < 0) {
        out.add(_Alert(
          icon: Ph.storefront,
          color: BakeryTheme.red,
          text: '${L.t('alertNegative')}: '
              '${Labels.pick(Labels.location, s.location)}',
          count: 0,
        ));
      }
    }
    final low = _invItems.where((i) => i.isLow).length;
    if (low > 0) {
      out.add(_Alert(
        icon: Ph.package,
        color: BakeryTheme.amber,
        text: L.t('alertLowStock'),
        count: low,
      ));
    }
    return out;
  }

  // -------------------------------------------------------------------- UI

  // The project's base currency is GTQ (quetzal, symbol Q); USD stays an
  // option on expense rows and is shown with its own $ symbol.
  static const _symbol = 'Q';

  String _fmtMoney(double v) =>
      NumberFormat.compactCurrency(symbol: _symbol, decimalDigits: 0).format(v);

  String _fmtMoneyFull(double v) =>
      NumberFormat.currency(symbol: _symbol, decimalDigits: 2).format(v);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: BakeryTheme.terracotta),
            const SizedBox(height: 12),
            Text(L.t('loading'), style: const TextStyle(color: BakeryTheme.brownSoft)),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Ph.cloudSlash, size: 48, color: BakeryTheme.brownSoft),
              const SizedBox(height: 12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: BakeryTheme.brownSoft)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Ph.arrowClockwise),
                label: Text(L.t('loading')),
                onPressed: _load,
              ),
            ],
          ),
        ),
      );
    }

    final hasData = _expenses.isNotEmpty || _sales.isNotEmpty || _losses.isNotEmpty;

    return PageBody(
      title: L.t('navDashboard'),
      onRefresh: _load,
      children: [
        // The sidebar carries the logo on desktop.
        if (!isDesktop(context)) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              'assets/logo.png',
              height: 40,
              errorBuilder: (_, __, ___) => const Icon(Ph.bread,
                  color: BakeryTheme.terracotta),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _filterBar(),
        const SizedBox(height: 8),
        if (!hasData) _emptyCard() else ...[_kpiRow(), const SizedBox(height: 4), _cards()],
      ],
    );
  }

  /// Chart beside alerts, then the breakdowns in two columns; one column
  /// (alerts last) when there is not enough width.
  Widget _cards() {
    return LayoutBuilder(
      builder: (context, box) {
        final breakdowns = <Widget>[
          _categoryChart(),
          _topVendorsCard(),
          _locationCard(),
          if (_losses.isNotEmpty) _lossesChart(),
          _forecastCard(),
          _taxesCard(),
        ];
        Widget column(Iterable<Widget> cards) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...cards],
            );
        if (box.maxWidth < 860) {
          return column(
              [_revenueVsExpensesChart(), ...breakdowns, _alertsCard()]);
        }
        Widget row(Widget left, Widget right, {int leftFlex = 1}) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: leftFlex, child: left),
                const SizedBox(width: 8),
                Expanded(child: right),
              ],
            );
        return column([
          row(_revenueVsExpensesChart(), _alertsCard(), leftFlex: 2),
          row(
            column([for (var i = 0; i < breakdowns.length; i += 2) breakdowns[i]]),
            column([for (var i = 1; i < breakdowns.length; i += 2) breakdowns[i]]),
          ),
        ]);
      },
    );
  }

  // ------------------------------------------------------------- filter bar

  Widget _filterBar() {
    final ranges = <_Range, String>{
      _Range.today: L.t('today'),
      _Range.last7: L.t('last7'),
      _Range.last30: L.t('last30'),
      _Range.custom: L.t('custom'),
    };

    Widget heading(IconData icon, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: BakeryTheme.brownSoft),
            const SizedBox(width: 6),
            Text(text,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: BakeryTheme.brown)),
          ],
        );

    final rangeChips = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final e in ranges.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: _range == e.key,
            onSelected: (_) {
              setState(() => _range = e.key);
              if (e.key == _Range.custom && _customFrom == null) {
                _pickCustomRange();
              } else {
                _load();
              }
            },
          ),
        if (_range == _Range.custom)
          TextButton.icon(
            icon: const Icon(Ph.calendarPlus, size: 18),
            label:
                Text(_customLabel(), style: const TextStyle(fontSize: 13)),
            onPressed: _pickCustomRange,
          ),
      ],
    );

    final locationChips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final id in ['', ...Labels.location.keys])
          ChoiceChip(
            label: Text(id.isEmpty
                ? L.t('allLocations')
                : Labels.pick(Labels.location, id)),
            selected: _location == id,
            onSelected: (_) {
              setState(() => _location = id);
              _load();
            },
          ),
      ],
    );

    final dateGroup = [
      heading(Ph.calendarBlank, L.t('dateRange')),
      const SizedBox(height: 8),
      rangeChips,
    ];
    final locationGroup = [
      heading(Ph.storefront, L.t('location')),
      const SizedBox(height: 8),
      locationChips,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: isDesktop(context)
            ? Wrap(
                spacing: 32,
                runSpacing: 12,
                children: [
                  for (final group in [dateGroup, locationGroup])
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: group,
                    ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...dateGroup,
                  const Divider(height: 20),
                  ...locationGroup,
                ],
              ),
      ),
    );
  }

  String _customLabel() {
    if (_customFrom == null || _customTo == null) return L.t('custom');
    final fmt = DateFormat('d MMM', L.lang);
    return '${fmt.format(_customFrom!)} – ${fmt.format(_customTo!)}';
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customFrom != null && _customTo != null
          ? DateTimeRange(start: _customFrom!, end: _customTo!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _customFrom = picked.start;
        _customTo = picked.end;
        _range = _Range.custom;
      });
      _load();
    }
  }

  // ------------------------------------------------------------------- KPIs

  Widget _kpiRow() {
    final rev = _revenueOf(_sales);
    final exp = _expenseOf(_expenses) + _lossOf(_losses);
    final net = rev - exp;
    final prevRev = _revenueOf(_prevSales);
    final prevExp = _expenseOf(_prevExpenses) + _lossOf(_prevLosses);
    final prevNet = prevRev - prevExp;

    return Row(
      children: [
        Expanded(
          child: _KpiTile(
            label: L.t('revenue'),
            value: _fmtMoney(rev),
            delta: _delta(rev, prevRev),
            color: BakeryTheme.green,
            icon: Ph.trendUp,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiTile(
            label: L.t('expenses'),
            value: _fmtMoney(exp),
            delta: _delta(exp, prevExp),
            color: BakeryTheme.terracotta,
            icon: Ph.trendDown,
            invertDelta: true,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiTile(
            label: L.t('net'),
            value: _fmtMoney(net),
            delta: _delta(net, prevNet),
            color: net >= 0 ? BakeryTheme.green : BakeryTheme.red,
            icon: net >= 0 ? Ph.piggyBank : Ph.warning,
          ),
        ),
      ],
    );
  }

  /// Percent change, or null when there is no previous baseline.
  double? _delta(double now, double before) {
    if (before == 0) return null;
    return (now - before) / before.abs() * 100;
  }

  // ----------------------------------------------------------------- charts

  Widget _sectionCard({required String title, required Widget child, Widget? trailing}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: BakeryTheme.brown)),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _revenueVsExpensesChart() {
    final buckets = _dailyBuckets();
    final hasRevenue = buckets.any((b) => b.revenue > 0);
    final hasExpenses = buckets.any((b) => b.expenses > 0);

    if (!hasRevenue && !hasExpenses) {
      return _sectionCard(
        title: L.t('revenueVsExpenses'),
        child: _noDataNote(),
      );
    }

    // Group by day when the range is long; keep daily otherwise.
    final grouped = buckets.length > 31 ? _weeklyBuckets(buckets) : buckets;
    final labelFmt = DateFormat(grouped.length > 14 ? 'd MMM' : 'd MMM', L.lang);

    return _sectionCard(
      title: L.t('revenueVsExpenses'),
      child: Column(
        children: [
          SizedBox(
            height: isDesktop(context) ? 300 : 200,
            child: LayoutBuilder(builder: (context, box) {
            // Two bars per bucket must fit beside the 44px value axis.
            final slot = (box.maxWidth - 44) / grouped.length;
            final barWidth = ((slot - 6) / 2).clamp(2.0, 22.0);
            final labels = math.max(1, (box.maxWidth / 80).floor());
            return BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: _maxOf(grouped) * 1.15,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => BakeryTheme.brown,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final b = grouped[group.x];
                      final kind = rodIndex == 0
                          ? L.t('revenue')
                          : L.t('expenses');
                      final val = rodIndex == 0 ? b.revenue : b.expenses;
                      return BarTooltipItem(
                        '${labelFmt.format(b.date)}\n$kind: ${_fmtMoneyFull(val)}',
                        const TextStyle(color: Colors.white, fontSize: 12),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(_fmtMoney(v),
                            style: const TextStyle(
                                fontSize: 10, color: BakeryTheme.brownSoft)),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= grouped.length) {
                          return const SizedBox.shrink();
                        }
                        // Thin out labels on wide ranges.
                        final step = (grouped.length / labels).ceil();
                        if (i % step != 0) return const SizedBox.shrink();
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(labelFmt.format(grouped[i].date),
                              style: const TextStyle(
                                  fontSize: 10, color: BakeryTheme.brownSoft)),
                        );
                      },
                    ),
                  ),
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (v) =>
                      const FlLine(color: BakeryTheme.crust, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var i = 0; i < grouped.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 2,
                      barRods: [
                        BarChartRodData(
                          toY: grouped[i].revenue,
                          color: BakeryTheme.green,
                          width: barWidth,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        BarChartRodData(
                          toY: grouped[i].expenses,
                          color: BakeryTheme.terracotta,
                          width: barWidth,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                ],
              ),
            );
            }),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(BakeryTheme.green, L.t('revenue')),
              const SizedBox(width: 16),
              _legendDot(BakeryTheme.terracotta, L.t('expenses')),
            ],
          ),
        ],
      ),
    );
  }

  double _maxOf(List<_DayBucket> buckets) {
    var m = 0.0;
    for (final b in buckets) {
      m = math.max(m, math.max(b.revenue, b.expenses));
    }
    return m == 0 ? 100 : m;
  }

  /// Collapse daily buckets into weeks for long ranges.
  List<_DayBucket> _weeklyBuckets(List<_DayBucket> daily) {
    final out = <_DayBucket>[];
    for (var i = 0; i < daily.length; i += 7) {
      final end = math.min(i + 7, daily.length);
      final w = _DayBucket(date: daily[i].date);
      for (var j = i; j < end; j++) {
        w.revenue += daily[j].revenue;
        w.expenses += daily[j].expenses;
      }
      out.add(w);
    }
    return out;
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: BakeryTheme.brownSoft)),
      ],
    );
  }

  Widget _categoryChart() {
    final byCat = _byCategory();
    if (byCat.isEmpty) {
      return _sectionCard(title: L.t('byCategory'), child: _noDataNote());
    }
    final entries = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxVal = entries.first.value;

    return _sectionCard(
      title: L.t('byCategory'),
      child: Column(
        children: [
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _barRow(
                label: Labels.pick(Labels.category, e.key),
                value: e.value,
                fraction: maxVal == 0 ? 0 : e.value / maxVal,
                color: BakeryTheme.terracotta,
              ),
            ),
        ],
      ),
    );
  }

  Widget _topVendorsCard() {
    final top = _topVendors();
    if (top.isEmpty) {
      return _sectionCard(title: L.t('topVendors'), child: _noDataNote());
    }
    final maxVal = top.first.$2;
    return _sectionCard(
      title: L.t('topVendors'),
      child: Column(
        children: [
          for (final t in top)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _barRow(
                label: t.$1,
                value: t.$2,
                fraction: maxVal == 0 ? 0 : t.$2 / maxVal,
                color: BakeryTheme.brownSoft,
              ),
            ),
        ],
      ),
    );
  }

  Widget _barRow({
    required String label,
    required double value,
    required double fraction,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: BakeryTheme.brown)),
            ),
            const SizedBox(width: 8),
            Text(_fmtMoneyFull(value),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: BakeryTheme.brown)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: BakeryTheme.crust,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  Widget _locationCard() {
    final stats = _locationStats();
    if (stats.isEmpty) {
      return _sectionCard(title: L.t('byLocation'), child: _noDataNote());
    }
    return _sectionCard(
      title: L.t('byLocation'),
      child: Column(
        children: [
          for (final s in stats)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: s.location == 'panna'
                    ? BakeryTheme.crust.withValues(alpha: 0.5)
                    : BakeryTheme.cream,
                borderRadius: BorderRadius.circular(12),
                border: s.location == 'panna'
                    ? Border.all(color: BakeryTheme.amber, width: 1.5)
                    : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              Labels.pick(Labels.location, s.location),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: BakeryTheme.brown),
                            ),
                            if (s.location == 'panna') ...[
                              const SizedBox(width: 6),
                              const Icon(Ph.pushPin,
                                  size: 14, color: BakeryTheme.amber),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${L.t('revenue')}: ${_fmtMoneyFull(s.revenue)}   ·   '
                          '${L.t('expenses')}: ${_fmtMoneyFull(s.expenses + s.losses)}',
                          style: const TextStyle(
                              fontSize: 12, color: BakeryTheme.brownSoft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _fmtMoneyFull(s.net),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: s.net >= 0
                              ? BakeryTheme.green
                              : BakeryTheme.red,
                        ),
                      ),
                      Text(L.t('net'),
                          style: const TextStyle(
                              fontSize: 11, color: BakeryTheme.brownSoft)),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _lossesChart() {
    final byReason = _lossesByReason();
    if (byReason.isEmpty) return const SizedBox.shrink();
    final entries = byReason.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxVal = entries.first.value;

    return _sectionCard(
      title: L.t('lossesByReason'),
      child: Column(
        children: [
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _barRow(
                label: Labels.pick(Labels.lossReason, e.key),
                value: e.value,
                fraction: maxVal == 0 ? 0 : e.value / maxVal,
                color: BakeryTheme.red,
              ),
            ),
        ],
      ),
    );
  }

  /// 30/60/90-day cash & tax forecast from the trailing-30-day run rate.
  /// Purely an estimate (see forecastNote); tax is a flat 12% VAT proxy on
  /// projected revenue (Guatemalan IVA rate).
  Widget _forecastCard() {
    final revPerDay = _fcSales.isEmpty ? 0.0 : _revenueOf(_fcSales) / 30;
    final expPerDay =
        _fcExpenses.isEmpty ? 0.0 : _expenseOf(_fcExpenses) / 30;

    Widget row(String label, double Function(int days) f,
        {Color? color}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 13, color: BakeryTheme.brownSoft)),
            ),
            for (final days in const [30, 60, 90])
              SizedBox(
                width: 84,
                child: Text(
                  _fmtMoney(f(days)),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return _sectionCard(
      title: L.t('forecast'),
      child: revPerDay <= 0 && expPerDay <= 0
          ? _noDataNote()
          : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                const Expanded(child: SizedBox.shrink()),
                for (final label in [L.t('in30'), L.t('in60'), L.t('in90')])
                  SizedBox(
                    width: 84,
                    child: Text(label,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: BakeryTheme.brown)),
                  ),
              ],
            ),
          ),
          row(L.t('projectedRevenue'),
              (d) => revPerDay * d, color: BakeryTheme.green),
          row(L.t('projectedExpenses'),
              (d) => expPerDay * d, color: BakeryTheme.red),
          row(L.t('projectedCash'), (d) => (revPerDay - expPerDay) * d,
              color: BakeryTheme.brown),
          row(L.t('estTax'), (d) => revPerDay * d * 0.12,
              color: BakeryTheme.brownSoft),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Ph.info,
                  size: 14, color: BakeryTheme.brownSoft),
              const SizedBox(width: 6),
              Expanded(
                child: Text(L.t('forecastNote'),
                    style: const TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: BakeryTheme.brownSoft)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _alertsCard() {
    final alerts = _alerts();
    return _sectionCard(
      title: L.t('alerts'),
      child: alerts.isEmpty
          ? Row(
              children: [
                const Icon(Ph.checkCircle, color: BakeryTheme.green, size: 20),
                const SizedBox(width: 8),
                Text(L.t('noAlerts'),
                    style: const TextStyle(color: BakeryTheme.brownSoft)),
              ],
            )
          : Column(
              children: [
                for (final a in alerts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(a.icon, color: a.color, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(a.text,
                              style: const TextStyle(
                                  fontSize: 13, color: BakeryTheme.brown)),
                        ),
                        if (a.count > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: a.color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('${a.count}',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: a.color)),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _noDataNote() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(Ph.info, size: 18, color: BakeryTheme.brownSoft),
          const SizedBox(width: 8),
          Expanded(
            child: Text(L.t('noData'),
                style: const TextStyle(
                    fontSize: 13, color: BakeryTheme.brownSoft)),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Ph.chartBar, size: 48, color: BakeryTheme.brownSoft),
            const SizedBox(height: 12),
            Text(L.t('noData'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: BakeryTheme.brownSoft)),
            const SizedBox(height: 4),
            Text(
              L.lang == L.es
                  ? 'Captura gastos y sincroniza ventas para ver el panel.'
                  : 'Capture expenses and sync sales to see the dashboard.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: BakeryTheme.brownSoft),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- SAT taxes

  /// Regime selector: the two Guatemalan registration regimes the estimates
  /// switch between. Persisted per device (localStorage).
  Widget _regimeToggle() {
    Widget option(String regime, String label) {
      final selected = _regime == regime;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (_regime == regime) return;
          setState(() => _regime = regime);
          saveTaxRegime(regime);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? BakeryTheme.terracotta : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? BakeryTheme.terracotta
                  : BakeryTheme.crust,
            ),
          ),
          child: Text(label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : BakeryTheme.brownSoft,
              )),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        option('simplificado', L.t('regimeSimplificado')),
        const SizedBox(width: 6),
        option('trimestral', L.t('regimeTrimestral')),
      ],
    );
  }

  /// Estimates for the current period plus recorded obligations. Estimates
  /// come from the period's sales data (see tax_estimate.dart); a recorded
  /// cbtax row for the same period + tax type replaces its estimate.
  Widget _taxesCard() {
    final salesTax = _sales.fold(0.0, (s, e) => s + e.taxAmount);
    final salesNet = _revenueOf(_sales);
    final profit = salesNet - _expenseOf(_expenses);
    final estimates = estimateUpcoming(
      regime: _regime,
      month: _today,
      salesTaxAmount: salesTax,
      salesNet: salesNet,
      periodProfit: profit,
    );

    final recordedKeys =
        _taxes.map((t) => '${t.taxType}|${t.period}').toSet();
    final openEstimates = estimates
        .where((e) => !recordedKeys.contains('${e.taxType}|${e.period}'))
        .toList();
    final unpaid = _taxes.where((t) => !t.paid).toList()
      ..sort((a, b) => a.period.compareTo(b.period));
    final recentPaid = (_taxes.where((t) => t.paid).toList()
      ..sort((a, b) => b.paidDate?.compareTo(a.paidDate ?? a.date) ??
          b.date.compareTo(a.date)))
        .take(3)
        .toList();

    Widget estimateRow(TaxEstimate e) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Icon(Ph.percent, size: 16, color: BakeryTheme.amber),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${Labels.pick(Labels.taxType, e.taxType)} · '
                      '${e.period} · ${e.form}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: BakeryTheme.brown),
                    ),
                    Text(
                      '${L.t('taxDue')}: ${DateFormat('d MMM yyyy', L.lang).format(e.dueDate)}',
                      style: const TextStyle(
                          fontSize: 11, color: BakeryTheme.brownSoft),
                    ),
                  ],
                ),
              ),
              Text(_fmtMoneyFull(e.amount),
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: BakeryTheme.brown)),
              const SizedBox(width: 6),
              TextButton(
                onPressed: _taxBusy ? null : () => _recordEstimate(e),
                child: Text(L.t('markPaid')),
              ),
            ],
          ),
        );

    Widget recordedRow(Tax t) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Icon(
                t.paid ? Ph.checkCircle : Ph.receipt,
                size: 16,
                color: t.paid ? BakeryTheme.green : BakeryTheme.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${Labels.pick(Labels.taxType, t.taxType)} · '
                      '${t.period}'
                      '${t.form.isEmpty ? '' : ' · ${t.form}'}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.paid
                              ? BakeryTheme.brownSoft
                              : BakeryTheme.brown,
                          decoration: t.paid ? TextDecoration.lineThrough : null),
                    ),
                    if (t.notes.isNotEmpty)
                      Text(t.notes,
                          style: const TextStyle(
                              fontSize: 11, color: BakeryTheme.brownSoft)),
                  ],
                ),
              ),
              Text(_fmtMoneyFull(t.amount),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.paid
                          ? BakeryTheme.brownSoft
                          : BakeryTheme.brown)),
              if (!t.paid) ...[
                const SizedBox(width: 6),
                TextButton(
                  onPressed: _taxBusy ? null : () => _markTaxPaid(t),
                  child: Text(L.t('markPaid')),
                ),
                IconButton(
                  tooltip: L.t('delete'),
                  icon: const Icon(Ph.trash, size: 16),
                  color: BakeryTheme.red,
                  onPressed: _taxBusy ? null : () => _deleteTax(t),
                ),
              ] else ...[
                const SizedBox(width: 6),
                Text(L.t('taxPaid'),
                    style: const TextStyle(
                        fontSize: 11, color: BakeryTheme.green)),
              ],
            ],
          ),
        );

    final hasAnything =
        openEstimates.isNotEmpty || unpaid.isNotEmpty || recentPaid.isNotEmpty;

    return _sectionCard(
      title: L.t('upcomingTaxes'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _regimeToggle(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: L.t('addTax'),
            icon: const Icon(Ph.plus, size: 20),
            onPressed: _taxBusy ? null : _addTax,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${L.t('regime')}: ${_regime == 'trimestral' ? L.t('regimeTrimestralHint') : L.t('regimeSimplificadoHint')}',
            style: const TextStyle(
                fontSize: 12, fontStyle: FontStyle.italic, color: BakeryTheme.brownSoft),
          ),
          const SizedBox(height: 10),
          if (!hasAnything)
            _noDataNote()
          else ...[
            for (final t in unpaid) recordedRow(t),
            for (final e in openEstimates) estimateRow(e),
            if (recentPaid.isNotEmpty) ...[
              const Divider(height: 16),
              for (final t in recentPaid) recordedRow(t),
            ],
          ],
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Ph.info, size: 14, color: BakeryTheme.brownSoft),
              const SizedBox(width: 6),
              Expanded(
                child: Text(L.t('taxEstimateNote'),
                    style: const TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: BakeryTheme.brownSoft)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Records an estimate as paid: creates a paid cbtax row for its period.
  Future<void> _recordEstimate(TaxEstimate e) async {
    setState(() => _taxBusy = true);
    try {
      final api = ref.read(apiProvider);
      await api.save('cbtax', '', {
        'date': _ymd(_today),
        'taxtype': e.taxType,
        'period': e.period,
        'form': e.form,
        'amount': e.amount,
        'currency': 'GTQ',
        'paid': true,
        'paiddate': _ymd(_today),
        'notes': L.t('taxEstimateNote'),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(L.t('taxMarkedPaid')),
        backgroundColor: BakeryTheme.green,
      ));
      await _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$err'),
        backgroundColor: BakeryTheme.red,
      ));
      setState(() => _taxBusy = false);
    }
  }

  Future<void> _markTaxPaid(Tax t) async {
    setState(() => _taxBusy = true);
    try {
      await ref.read(apiProvider).save('cbtax', t.id, {
        ...t.toMap(),
        'paid': true,
        'paiddate': _ymd(_today),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(L.t('taxMarkedPaid')),
        backgroundColor: BakeryTheme.green,
      ));
      await _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$err'),
        backgroundColor: BakeryTheme.red,
      ));
      setState(() => _taxBusy = false);
    }
  }

  Future<void> _deleteTax(Tax t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.t('delete')),
        content: Text(
            '${Labels.pick(Labels.taxType, t.taxType)} · ${t.period}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L.t('delete'),
                style: const TextStyle(color: BakeryTheme.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _taxBusy = true);
    try {
      await ref.read(apiProvider).delete('cbtax', t.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(L.t('taxDeleted')),
        backgroundColor: BakeryTheme.green,
      ));
      await _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$err'),
        backgroundColor: BakeryTheme.red,
      ));
      setState(() => _taxBusy = false);
    }
  }

  /// Manual tax entry, pre-filled with the current regime's first open
  /// estimate when there is one.
  Future<void> _addTax() async {
    final estimates = estimateUpcoming(
      regime: _regime,
      month: _today,
      salesTaxAmount: _sales.fold(0.0, (s, e) => s + e.taxAmount),
      salesNet: _revenueOf(_sales),
      periodProfit: _revenueOf(_sales) - _expenseOf(_expenses),
    );
    final saved = await showPanel<bool>(
      context,
      width: 460,
      builder: (_) => _TaxSheet(
        initialType: estimates.isEmpty ? 'iva' : estimates.first.taxType,
        initialPeriod: periodKey(_today),
        initialForm: estimates.isEmpty ? 'SAT-2237' : estimates.first.form,
        initialAmount: estimates.isEmpty ? 0 : estimates.first.amount,
      ),
    );
    if (saved == true) await _load();
  }
}

// ------------------------------------------------------------------ helpers

class _DayBucket {
  final DateTime date;
  double revenue = 0;
  double expenses = 0;
  _DayBucket({required this.date});
}

class _LocationStat {
  final String location;
  final double revenue;
  final double expenses;
  final double losses;
  double get net => revenue - expenses - losses;
  _LocationStat({
    required this.location,
    required this.revenue,
    required this.expenses,
    required this.losses,
  });
}

class _Alert {
  final IconData icon;
  final Color color;
  final String text;
  final int count;
  _Alert({required this.icon, required this.color, required this.text, this.count = 0});
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final double? delta;
  final Color color;
  final IconData icon;
  final bool invertDelta;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.delta,
    required this.color,
    required this.icon,
    this.invertDelta = false,
  });

  @override
  Widget build(BuildContext context) {
    final showDelta = delta != null;
    final up = (delta ?? 0) >= 0;
    // For expenses, "up" is bad; for revenue/net, "up" is good.
    final good = invertDelta ? !up : up;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: BakeryTheme.brownSoft)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            if (showDelta)
              Row(
                children: [
                  Icon(
                    up ? Ph.arrowUp : Ph.arrowDown,
                    size: 12,
                    color: good ? BakeryTheme.green : BakeryTheme.red,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${delta!.abs().toStringAsFixed(0)}%',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: good ? BakeryTheme.green : BakeryTheme.red),
                  ),
                ],
              )
            else
              Text(L.t('vsPrev'),
                  style: const TextStyle(
                      fontSize: 10, color: BakeryTheme.brownSoft)),
          ],
        ),
      ),
    );
  }
}

/// Manual SAT tax entry (dashboard taxes card). Saves a cbtax row; pre-filled
/// from the current regime's first open estimate when the card has one.
class _TaxSheet extends ConsumerStatefulWidget {
  final String initialType;
  final String initialPeriod;
  final String initialForm;
  final double initialAmount;

  const _TaxSheet({
    required this.initialType,
    required this.initialPeriod,
    required this.initialForm,
    required this.initialAmount,
  });

  @override
  ConsumerState<_TaxSheet> createState() => _TaxSheetState();
}

class _TaxSheetState extends ConsumerState<_TaxSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(
      text: widget.initialAmount <= 0
          ? ''
          : widget.initialAmount.toStringAsFixed(2));
  late final TextEditingController _period =
      TextEditingController(text: widget.initialPeriod);
  late final TextEditingController _form =
      TextEditingController(text: widget.initialForm);
  late final TextEditingController _notes = TextEditingController();
  late String _taxType = widget.initialType;
  bool _paid = false;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _period.dispose();
    _form.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final now = DateTime.now();
      final ymd =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      await ref.read(apiProvider).save('cbtax', '', {
        'date': ymd,
        'taxtype': _taxType,
        'period': _period.text.trim(),
        'form': _form.text.trim(),
        'amount': double.parse(_amount.text.trim()),
        'currency': 'GTQ',
        'paid': _paid,
        if (_paid) 'paiddate': ymd,
        'notes': _notes.text.trim(),
      });
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(
        content: Text(L.t('taxRecorded')),
        backgroundColor: BakeryTheme.green,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(
        content: Text('$e'),
        backgroundColor: BakeryTheme.red,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(L.t('addTax'),
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: BakeryTheme.brown)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _taxType,
                  decoration: InputDecoration(labelText: L.t('taxType')),
                  items: [
                    for (final e in Labels.taxType.entries)
                      DropdownMenuItem(
                        value: e.key,
                        child: Text(Labels.pick(Labels.taxType, e.key)),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _taxType = v ?? _taxType),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  decoration:
                      InputDecoration(labelText: '${L.t('amount')} (GTQ)'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final d = double.tryParse((v ?? '').trim());
                    if (d == null || d <= 0) return L.t('required');
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _period,
                        decoration: InputDecoration(
                            labelText: L.t('taxPeriod'),
                            hintText: '2026-11'),
                        validator: (v) =>
                            (v ?? '').trim().isEmpty ? L.t('required') : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _form,
                        decoration: InputDecoration(
                            labelText: L.t('taxForm'), hintText: 'SAT-2237'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  decoration: InputDecoration(labelText: L.t('notes')),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _paid,
                  onChanged: (v) => setState(() => _paid = v ?? false),
                  title: Text(L.t('taxPaid'),
                      style: const TextStyle(fontSize: 14)),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: Text(L.t('cancel')),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Text(L.t('save')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
