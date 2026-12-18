import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../csv_utils.dart';
import '../file_picker.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../sync_utils.dart';
import '../theme/bakery_theme.dart';
import '../token_store.dart';
import '../core/ph.dart';

/// Loyverse sales sync (manager/owner only, opened from Settings).
///
/// Two paths:
///  - CSV import (works today): export a sales CSV from Loyverse Back
///    Office and import it here. Rows are upserted by date+register, so
///    re-importing the same export never duplicates sales.
///  - API sync (future): token field is wired to localStorage now; the
///    actual API calls land when a token is available.
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  bool _busy = false;

  Future<void> _importCsv() async {
    final picked = await pickFile(accept: '.csv,text/csv');
    if (picked == null) return;
    if (!picked.name.toLowerCase().endsWith('.csv')) {
      _snack(L.t('csvOnly'), error: true);
      return;
    }
    final parsed = parseCsv(utf8.decode(picked.bytes, allowMalformed: true));
    if (!mounted) return;
    if (parsed.headers.isEmpty || parsed.rows.isEmpty) {
      _snack(L.t('csvOnly'), error: true);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _LoyverseImportSheet(
        fileName: picked.name,
        headers: parsed.headers,
        rows: parsed.rows,
      ),
    );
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
    return Scaffold(
      appBar: AppBar(title: Text(L.t('syncLoyverse'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: BakeryTheme.crust,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Ph.info,
                      color: BakeryTheme.terracotta, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(L.t('loyverseHint'),
                        style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Ph.cloudArrowUp,
                      color: BakeryTheme.terracotta),
                  title: Text(L.t('importCsv')),
                  subtitle: Text(L.t('csvHint')),
                  onTap: _busy ? null : _importCsv,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Ph.plugs,
                      color: BakeryTheme.brownSoft),
                  title: Text(L.t('syncNow')),
                  subtitle: Text(L.t('notAvailable')),
                  enabled: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _ApiTokenSection(),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- API token

class _ApiTokenSection extends ConsumerStatefulWidget {
  const _ApiTokenSection();

  @override
  ConsumerState<_ApiTokenSection> createState() => _ApiTokenSectionState();
}

class _ApiTokenSectionState extends ConsumerState<_ApiTokenSection> {
  late final TextEditingController _ctrl =
      TextEditingController(text: loadLoyverseToken());

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    saveLoyverseToken(_ctrl.text.trim());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(L.t('tokenSaved')),
        backgroundColor: BakeryTheme.green,
      ),
    );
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
                const Icon(Ph.key, color: BakeryTheme.terracotta),
                const SizedBox(width: 8),
                Text(L.t('apiToken'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            Text(L.t('apiTokenHint'),
                style: const TextStyle(
                    fontSize: 13, color: BakeryTheme.brownSoft)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: 'loyverse_api_token…',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BakeryTheme.terracotta,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(L.t('saveToken')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------- CSV import sheet

/// Target fields a CSV column can be mapped to, with the l10n key for each.
const _saleTargets = <String, String>{
  'date': 'date',
  'register': 'register',
  'orders': 'ordersNum',
  'grossamount': 'grossAmount',
  'taxamount': 'taxAmount',
  'netamount': 'netAmount',
  'location': 'location',
};

/// Keyword hints for auto-mapping Loyverse headers (lowercased substrings).
const _saleHints = <String, List<String>>{
  'date': ['date', 'fecha'],
  'register': ['register', 'caja', 'terminal', 'store', 'sucursal', 'branch'],
  'orders': ['sales', 'ventas', 'orders', 'tickets', '#'],
  'grossamount': ['gross', 'bruto', 'subtotal'],
  'taxamount': ['tax', 'iva', 'impuesto'],
  'netamount': ['net', 'neto', 'total'],
  'location': ['location', 'sucursal', 'tienda', 'store', 'branch', 'sede'],
};

class _LoyverseImportSheet extends ConsumerStatefulWidget {
  final String fileName;
  final List<String> headers;
  final List<List<String>> rows;

  const _LoyverseImportSheet({
    required this.fileName,
    required this.headers,
    required this.rows,
  });

  @override
  ConsumerState<_LoyverseImportSheet> createState() => _LoyverseImportSheetState();
}

class _LoyverseImportSheetState extends ConsumerState<_LoyverseImportSheet> {
  late final Map<String, int> _mapping = _autoMap();
  bool _busy = false;

  Map<String, int> _autoMap() {
    final m = <String, int>{};
    for (final t in _saleTargets.keys) {
      m[t] = -1;
      final hints = _saleHints[t]!;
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

  Future<void> _sync() async {
    setState(() => _busy = true);
    final api = ref.read(apiProvider);
    final messenger = ScaffoldMessenger.of(context);

    // Existing sales, keyed by date+register for upsert.
    final existing = <String, String>{};
    try {
      for (var page = 1; page <= 5; page++) {
        final r = await api.search('cbsale',
            terms: const [
              {'field': 'id', 'operation': 'matches', 'value': '*'}
            ],
            hitsPerPage: 1000,
            page: page);
        for (final m in r.results) {
          final s = Sale.fromMap(m['id']?.toString() ?? '', m);
          existing['${saleDayKey(s.date)}|${s.register.toLowerCase()}'] =
              s.id;
        }
        if (r.results.length < 1000) break;
      }
    } catch (e) {
      _fail(messenger, 'load existing sales: $e');
      return;
    }

    var created = 0;
    var updated = 0;
    var skipped = 0;
    try {
      for (var r = 0; r < widget.rows.length; r++) {
        final date = parseSaleDate(_cell(r, 'date'));
        final register = _cell(r, 'register');
        if (date == null || register.isEmpty) {
          skipped++;
          continue;
        }
        final net = parseSaleAmount(_cell(r, 'netamount')) ??
            parseSaleAmount(_cell(r, 'grossamount')) ??
            0;
        final sale = Sale(
          id: '',
          date: date,
          location: mapSaleLocation(_cell(r, 'location')),
          register: register,
          netAmount: net,
          grossAmount: parseSaleAmount(_cell(r, 'grossamount')) ?? net,
          taxAmount: parseSaleAmount(_cell(r, 'taxamount')) ?? 0,
          orders: parseSaleAmount(_cell(r, 'orders'))?.round() ?? 0,
          imported: true,
        );
        final key = '${saleDayKey(date)}|${register.toLowerCase()}';
        final existingId = existing[key];
        final newId =
            await api.save('cbsale', existingId ?? '', sale.toMap());
        if (existingId == null) {
          existing[key] = newId;
          created++;
        } else {
          updated++;
        }
      }
      if (mounted) Navigator.pop(context);
      final parts = <String>[
        if (created > 0) '$created ${L.t('salesImported')}',
        if (updated > 0) '$updated ${L.t('salesUpdated')}',
        if (skipped > 0) '$skipped ${L.t('rowsNeedDate')}',
      ];
      messenger.showSnackBar(
        SnackBar(
          content: Text(parts.join(' · ')),
          backgroundColor:
              skipped > 0 ? BakeryTheme.amber : BakeryTheme.green,
        ),
      );
    } catch (e) {
      _fail(messenger, 'sync: $e');
    }
  }

  void _fail(ScaffoldMessengerState messenger, String msg) {
    if (mounted) setState(() => _busy = false);
    messenger.showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: BakeryTheme.red),
    );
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
            ..._saleTargets.keys.map(_buildMappingRow),
            const SizedBox(height: 16),
            Text(L.t('preview'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _buildPreview(),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _sync,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Ph.arrowsClockwise),
                label: Text('${L.t('syncNow')} (${widget.rows.length})'),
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
            child: Text(L.t(_saleTargets[target]!),
                style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<int>(
              isDense: true,
              value: _mapping[target],
              decoration: const InputDecoration(
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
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
          columns: _saleTargets.entries
              .map((e) => DataColumn(label: Text(L.t(e.value))))
              .toList(),
          rows: [
            for (var r = 0; r < preview.length; r++)
              DataRow(cells: [
                for (final t in _saleTargets.keys)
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
