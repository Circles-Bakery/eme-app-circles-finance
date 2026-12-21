import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../csv_utils.dart';
import '../file_picker.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import 'sync_screen.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

/// Settings: CSV import (with column mapping + preview), QuickBooks CSV
/// export, and staff role management. Manager/owner only (gated in main).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _importCsv() async {
    final picked = await pickFile(accept: '.csv,text/csv');
    if (picked == null) return;
    if (!picked.name.toLowerCase().endsWith('.csv')) {
      _snack(L.t('csvOnly'), error: true);
      return;
    }
    final parsed = parseCsv(String.fromCharCodes(picked.bytes));
    if (!mounted) return;
    if (parsed.headers.isEmpty || parsed.rows.isEmpty) {
      _snack(L.t('csvOnly'), error: true);
      return;
    }
    await showPanel<void>(
      context,
      width: 860,
      builder: (_) => _CsvImportSheet(
        fileName: picked.name,
        headers: parsed.headers,
        rows: parsed.rows,
      ),
    );
  }

  Future<void> _exportQuickBooks() async {
    setState(() => _busy = true);
    try {
      final api = ref.read(apiProvider);
      // Pull everything, two pages of 1000 is plenty for a bakery.
      // NOTE: the search API NPEs on empty terms, so always send at least
      // one term — an id wildcard matches every row.
      final rows = <Map<String, dynamic>>[];
      for (var page = 1; page <= 2; page++) {
        final r = await api.search('cbexpense',
            terms: const [
              {'field': 'id', 'operation': 'matches', 'value': '*'}
            ],
            hitsPerPage: 1000,
            page: page);
        rows.addAll(r.results);
        if (r.results.length < 1000) break;
      }
      final data = rows.map((m) {
        final e = Expense.fromMap(m['id'].toString(), m);
        return {
              'date': m['date'],
              'amount': m['amount'],
              'category': Labels.pick(Labels.category, e.category),
              'vendor': e.vendor,
              'notes': e.notes,
              'currency': e.currency,
            };
      }).toList();
      final csv = buildQuickBooksCsv(data);
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      downloadBytes('circles-bakery-expenses-$stamp.csv', utf8.encode(csv));
      _snack(L.t('exportDone'));
    } catch (e) {
      _snack('$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? BakeryTheme.red : BakeryTheme.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Pushed as a route when compact; a sidebar page (no app bar) on desktop.
    final pushed = Navigator.of(context).canPop();
    final actions = Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Ph.uploadSimple,
                      color: BakeryTheme.terracotta),
                  title: Text(L.t('importCsv')),
                  subtitle: Text(L.t('csvHint')),
                  onTap: _busy ? null : _importCsv,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Ph.downloadSimple,
                      color: BakeryTheme.terracotta),
                  title: Text(L.t('exportQbo')),
                  onTap: _busy ? null : _exportQuickBooks,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Ph.arrowsClockwise,
                      color: BakeryTheme.terracotta),
                  title: Text(L.t('syncLoyverse')),
                  onTap: _busy
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const SyncScreen()),
                          ),
                ),
              ],
            ),
    );
    return Scaffold(
      appBar: pushed ? AppBar(title: Text(L.t('settings'))) : null,
      body: PageBody(
        title: pushed ? null : L.t('settings'),
        maxWidth: 1100,
        children: [
          SplitView(
            leftWidth: 420,
            minWidth: 860,
            left: actions,
            right: const _StaffSection(),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- staff

class _StaffSection extends ConsumerStatefulWidget {
  const _StaffSection();

  @override
  ConsumerState<_StaffSection> createState() => _StaffSectionState();
}

class _StaffSectionState extends ConsumerState<_StaffSection> {
  List<StaffRole> _staff = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final staff = await loadStaff(ref.read(apiProvider));
    if (!mounted) return;
    setState(() {
      _staff = staff;
      _loading = false;
    });
  }

  Future<void> _setRole(StaffRole s, String role) async {
    final api = ref.read(apiProvider);
    try {
      await api.save('cbrole', s.id, {...s.toMap(), 'role': role});
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red));
      }
    }
  }

  Future<void> _addStaff() async {
    final usernameCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String role = 'staff';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.t('addStaff')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: usernameCtrl,
              decoration: InputDecoration(labelText: L.t('username')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: L.t('fullname')),
            ),
            const SizedBox(height: 12),
            StatefulBuilder(
              builder: (ctx2, setSt) => DropdownButtonFormField<String>(
                value: role,
                decoration: InputDecoration(labelText: L.t('role')),
                items: const ['owner', 'manager', 'staff']
                    .map((r) =>
                        DropdownMenuItem(value: r, child: Text(_roleLabel(r))))
                    .toList(),
                onChanged: (v) => setSt(() => role = v ?? 'staff'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L.t('save')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final username = usernameCtrl.text.trim();
    if (username.isEmpty) return;
    try {
      await ref.read(apiProvider).save('cbrole', '', {
            'username': username,
            'role': role,
            'fullname': nameCtrl.text.trim(),
          });
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red));
      }
    }
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'owner':
        return L.t('owner');
      case 'manager':
        return L.t('manager');
      default:
        return L.t('staffRole');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Ph.usersThree, color: BakeryTheme.terracotta),
                const SizedBox(width: 8),
                Text(L.t('staff'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _addStaff,
                  icon: const Icon(Ph.userPlus, size: 18),
                  label: Text(L.t('addStaff')),
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_staff.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(L.t('staffEmpty'),
                    style: const TextStyle(color: BakeryTheme.brownSoft)),
              )
            else
              ..._staff.map((s) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: BakeryTheme.crust,
                      child: Text(
                        (s.fullname.isNotEmpty
                                ? s.fullname
                                : s.username)
                            .substring(0, 1)
                            .toUpperCase(),
                        style: const TextStyle(color: BakeryTheme.brown),
                      ),
                    ),
                    title: Text(s.fullname.isEmpty ? s.username : s.fullname),
                    subtitle: s.fullname.isEmpty ? null : Text(s.username),
                    trailing: DropdownButton<String>(
                      value: _roleLabel(s.role),
                      underline: const SizedBox.shrink(),
                      items: ['owner', 'manager', 'staff']
                          .map((r) => DropdownMenuItem(
                              value: _roleLabel(r), child: Text(_roleLabel(r))))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        final role = v == L.t('owner')
                            ? 'owner'
                            : v == L.t('manager')
                                ? 'manager'
                                : 'staff';
                        if (role != s.role) _setRole(s, role);
                      },
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- CSV import

/// Target fields a CSV column can be mapped to, with the l10n key for each.
const _targets = <String, String>{
  'date': 'date',
  'location': 'location',
  'amount': 'amount',
  'category': 'category',
  'vendor': 'vendor',
  'paymentmethod': 'paymentMethod',
  'paidby': 'paidBy',
  'notes': 'notes',
};

/// Keyword hints for auto-mapping headers (lowercased substrings).
const _hints = <String, List<String>>{
  'date': ['date', 'fecha'],
  'location': ['location', 'sucursal', 'tienda', 'store', 'branch', 'sede'],
  'amount': ['amount', 'monto', 'total', 'importe', 'cost'],
  'category': ['category', 'categor', 'gasto', 'expense'],
  'vendor': ['vendor', 'proveedor', 'supplier', 'fornecedor'],
  'paymentmethod': ['payment', 'pago', 'method', 'metodo', 'método'],
  'paidby': ['paid', 'pagado', 'who', 'quem', 'pagopor'],
  'notes': ['note', 'nota', 'comment', 'comentario', 'description', 'descripcion'],
};

class _CsvImportSheet extends ConsumerStatefulWidget {
  final String fileName;
  final List<String> headers;
  final List<List<String>> rows;

  const _CsvImportSheet({
    required this.fileName,
    required this.headers,
    required this.rows,
  });

  @override
  ConsumerState<_CsvImportSheet> createState() => _CsvImportSheetState();
}

class _CsvImportSheetState extends ConsumerState<_CsvImportSheet> {
  /// target -> header index, or -1 when unmapped/skipped.
  late final Map<String, int> _mapping = _autoMap();
  bool _busy = false;

  Map<String, int> _autoMap() {
    final m = <String, int>{};
    for (final t in _targets.keys) {
      m[t] = -1;
      final hints = _hints[t]!;
      for (var i = 0; i < widget.headers.length; i++) {
        final h = widget.headers[i].toLowerCase();
        if (hints.any(h.contains)) {
          m[t] = i;
          break;
        }
      }
    }
    return m;
  }

  String _cell(int row, String target) {
    final i = _mapping[target] ?? -1;
    if (i < 0 || i >= widget.rows[row].length) return '';
    return widget.rows[row][i].trim();
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    final userId = ref.read(userIdProvider);
    final api = ref.read(apiProvider);
    final messenger = ScaffoldMessenger.of(context);
    var imported = 0;
    var skipped = 0;
    try {
      for (var r = 0; r < widget.rows.length; r++) {
        final amount = _parseAmount(_cell(r, 'amount'));
        if (amount == null || amount <= 0) {
          skipped++;
          continue;
        }
        final date = _parseDate(_cell(r, 'date')) ?? DateTime.now();
        final pay = _mapValue(_cell(r, 'paymentmethod'), Labels.paymentMethod,
            fallback: 'cash');
        final expense = Expense(
          id: '',
          date: date,
          location: _mapValue(_cell(r, 'location'), Labels.location,
              fallback: 'main'),
          amount: amount,
          currency: 'MXN',
          category: _mapValue(_cell(r, 'category'), Labels.category,
              fallback: 'other'),
          vendor: _cell(r, 'vendor'),
          paymentMethod: pay,
          paidBy: _cell(r, 'paidby').isNotEmpty
              ? _cell(r, 'paidby')
              : (userId ?? ''),
          notes: _cell(r, 'notes'),
          needsReview: pay == 'pettycash',
          expensesource: 'csvimport',
        );
        await api.save('cbexpense', '', expense.toMap());
        imported++;
      }
      if (mounted) Navigator.pop(context);
      final msg = '$imported ${L.t('imported')}'
          '${skipped > 0 ? ' · $skipped ${L.t('rowsSkipped')}' : ''}';
      messenger.showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: skipped > 0 ? BakeryTheme.amber : BakeryTheme.green,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red),
      );
    }
  }

  static double? _parseAmount(String s) {
    if (s.isEmpty) return null;
    final cleaned =
        s.replaceAll(RegExp(r'[^0-9.,-]'), '').replaceAll(',', '.');
    return double.tryParse(cleaned);
  }

  static DateTime? _parseDate(String s) {
    if (s.isEmpty) return null;
    for (final fmt in [
      RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$'),
      RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$'),
      RegExp(r'^(\d{1,2})-(\d{1,2})-(\d{4})$'),
    ]) {
      final m = fmt.firstMatch(s);
      if (m == null) continue;
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      final c = int.parse(m.group(3)!);
      // yyyy-MM-dd vs dd/MM/yyyy: 4-digit group tells us which.
      if (m.group(1)!.length == 4) {
        return DateTime(a, b, c);
      }
      // Ambiguous d/m vs m/d: assume d/M/yyyy (Mexico).
      return DateTime(c, b, a);
    }
    return null;
  }

  /// Maps free text to a list id by matching either language label, else
  /// falls back to [fallback].
  static String _mapValue(
    String value,
    Map<String, Map<String, String>> labels, {
    required String fallback,
  }) {
    if (value.isEmpty) return fallback;
    final v = value.toLowerCase();
    for (final entry in labels.entries) {
      if (entry.key.toLowerCase() == v) return entry.key;
      for (final label in entry.value.values) {
        if (label.toLowerCase() == v) return entry.key;
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${L.t('importCsv')} · ${widget.fileName}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('${widget.rows.length} ${L.t('importCount')}',
                style: const TextStyle(color: BakeryTheme.brownSoft)),
            const SizedBox(height: 16),
            Text(L.t('mapColumns'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ..._targets.keys.map(_buildMappingRow),
            const SizedBox(height: 16),
            Text(L.t('preview'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _buildPreview(),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _import,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Ph.uploadSimple),
                label: Text(
                    '${L.t('import')} (${widget.rows.length})'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: BakeryTheme.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMappingRow(String target) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(L.t(_targets[target]!),
                style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<int>(
              isDense: true,
              value: _mapping[target],
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
              items: [
                DropdownMenuItem<int>(value: -1, child: Text(L.t('skip'))),
                ...List.generate(widget.headers.length, (i) {
                  return DropdownMenuItem<int>(
                      value: i, child: Text(widget.headers[i]));
                }),
              ],
              onChanged: (v) => setState(() => _mapping[target] = v ?? -1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final preview = widget.rows.take(5).toList();
    if (preview.isEmpty) return const SizedBox.shrink();
    return Card(
      color: BakeryTheme.crust,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingTextStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          dataTextStyle: const TextStyle(fontSize: 12),
          columns: _targets.entries
              .map((e) =>
                  DataColumn(label: Text(L.t(e.value))))
              .toList(),
          rows: [
            for (var r = 0; r < preview.length; r++)
              DataRow(cells: [
                for (final t in _targets.keys)
                  DataCell(Text(
                    _cell(r, t),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )),
              ]),
          ],
        ),
      ),
    );
  }
}
