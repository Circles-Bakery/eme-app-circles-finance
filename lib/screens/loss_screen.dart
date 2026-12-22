import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

class LossScreen extends ConsumerStatefulWidget {
  const LossScreen({super.key});

  @override
  ConsumerState<LossScreen> createState() => _LossScreenState();
}

class _LossScreenState extends ConsumerState<LossScreen> {
  final _product = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _unit = TextEditingController();
  final _value = TextEditingController();
  final _notes = TextEditingController();

  DateTime _date = DateTime.now();
  String _location = 'main';
  String _reason = 'unsold';
  bool _busy = false;

  List<Map<String, dynamic>> _recent = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    setState(() => _loading = true);
    try {
      final api = ref.read(apiProvider);
      // NOTE: query on id, not date — `matches` does not work on date-type
      // fields (date matches * returns 0 hits); sorting uses dateDown.
      final page = await api.search('cbloss',
          terms: [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 30,
          sortBy: 'date desc');
      _recent = page.results;
    } catch (_) {
      _recent = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final product = _product.text.trim();
    if (product.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(L.t('required'))));
      return;
    }
    setState(() => _busy = true);
    try {
      final loss = Loss(
        id: '',
        date: _date,
        location: _location,
        product: product,
        quantity: double.tryParse(_quantity.text) ?? 1,
        unit: _unit.text.trim(),
        reason: _reason,
        estimatedValue: double.tryParse(_value.text.replaceAll(',', '.')) ?? 0,
        notes: _notes.text.trim(),
      );
      await ref.read(apiProvider).save('cbloss', '', loss.toMap());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('savedLoss'))));
      }
      _product.clear();
      _quantity.text = '1';
      _unit.clear();
      _value.clear();
      _notes.clear();
      _loadRecent();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', L.lang);
    final form = SubmitShortcut(
      onSubmit: _busy ? null : _save,
      child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(L.t('newLoss'),
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: BakeryTheme.brown)),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () async {
                        final p = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now());
                        if (p != null) setState(() => _date = p);
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: L.t('date'),
                          prefixIcon: const Icon(Ph.calendarBlank),
                        ),
                        child: Text(dateFmt.format(_date)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _location,
                      decoration: InputDecoration(
                        labelText: L.t('location'),
                        prefixIcon: const Icon(Ph.storefront),
                      ),
                      items: Labels.location.keys
                          .map((id) => DropdownMenuItem(
                              value: id,
                              child: Text(Labels.pick(Labels.location, id))))
                          .toList(),
                      onChanged: (v) => setState(() => _location = v ?? 'main'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _product,
                      decoration: InputDecoration(
                        labelText: L.t('product'),
                        prefixIcon: const Icon(Ph.cake),
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _quantity,
                            decoration:
                                InputDecoration(labelText: L.t('quantity')),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _unit,
                            decoration: InputDecoration(labelText: L.t('unit')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _reason,
                      decoration: InputDecoration(
                        labelText: L.t('reason'),
                        prefixIcon: const Icon(Ph.trash),
                      ),
                      items: Labels.lossReason.keys
                          .map((id) => DropdownMenuItem(
                              value: id,
                              child: Text(Labels.pick(Labels.lossReason, id))))
                          .toList(),
                      onChanged: (v) => setState(() => _reason = v ?? 'unsold'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _value,
                      decoration: InputDecoration(
                        labelText: L.t('estimatedValue'),
                        prefixIcon: const Icon(Ph.currencyDollar),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notes,
                      decoration:
                          InputDecoration(labelText: L.t('notes')),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _save,
                      icon: const Icon(Ph.floppyDisk),
                      label: Text(L.t('save')),
                    ),
                  ],
                ),
              ),
            ),
    );
    final recent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(L.t('recentLosses'),
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: BakeryTheme.brown)),
        const SizedBox(height: 8),
        if (_loading)
          const Center(
              child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ))
        else if (_recent.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(L.t('noLosses'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: BakeryTheme.brownSoft)),
            ),
          )
        else if (isDesktop(context))
          _buildRecentTable()
        else
          ..._recent.map((row) {
                final l = Loss.fromMap(row['id'].toString(), row);
                final fmt = DateFormat('d MMM', L.lang);
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: BakeryTheme.crust,
                      child: Icon(Ph.trash,
                          color: BakeryTheme.brown),
                    ),
                    title: Text(
                      '${l.product}${l.quantity > 1 ? ' ×${l.quantity.toInt()}' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${fmt.format(l.date)} · ${Labels.pick(Labels.location, l.location)} · ${Labels.pick(Labels.lossReason, l.reason)}'
                      '${l.estimatedValue > 0 ? ' · \$${l.estimatedValue.toStringAsFixed(2)}' : ''}',
                      style: const TextStyle(
                          fontSize: 13, color: BakeryTheme.brownSoft),
                    ),
                  ),
                );
              }),
      ],
    );

    return Scaffold(
      body: PageBody(
        title: L.t('navLosses'),
        onRefresh: _loadRecent,
        children: [SplitView(leftWidth: 360, left: form, right: recent)],
      ),
    );
  }

  Widget _buildRecentTable() {
    final fmt = DateFormat('d MMM', L.lang);
    return TableCard(
      columns: [
        DataColumn(label: Text(L.t('date'))),
        DataColumn(label: Text(L.t('product'))),
        DataColumn(label: Text(L.t('quantity')), numeric: true),
        DataColumn(label: Text(L.t('location'))),
        DataColumn(label: Text(L.t('reason'))),
        DataColumn(label: Text(L.t('estimatedValue')), numeric: true),
      ],
      rows: [
        for (final row in _recent)
          () {
            final l = Loss.fromMap(row['id'].toString(), row);
            final qty = l.quantity == l.quantity.roundToDouble()
                ? l.quantity.toStringAsFixed(0)
                : l.quantity.toString();
            return DataRow(cells: [
              DataCell(Text(fmt.format(l.date))),
              DataCell(Text(l.product)),
              DataCell(Text('$qty ${l.unit}'.trim())),
              DataCell(Text(Labels.pick(Labels.location, l.location))),
              DataCell(Text(Labels.pick(Labels.lossReason, l.reason))),
              DataCell(Text(l.estimatedValue > 0
                  ? '\$${l.estimatedValue.toStringAsFixed(2)}'
                  : '—')),
            ]);
          }(),
      ],
    );
  }
}
