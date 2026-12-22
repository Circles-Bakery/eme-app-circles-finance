import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/mediadb_api.dart';
import '../file_picker.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

class ExpenseScreen extends ConsumerStatefulWidget {
  const ExpenseScreen({super.key});

  @override
  ConsumerState<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends ConsumerState<ExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _vendor = TextEditingController();
  final _notes = TextEditingController();
  final _quantity = TextEditingController();
  final _unit = TextEditingController();

  DateTime _date = DateTime.now();
  String _location = 'main';
  String _currency = 'GTQ';
  String? _category;
  String _paymentMethod = 'cash';
  String? _receiptAssetId;
  bool _hasInvoice = false;
  bool _busy = false;

  List<Map<String, dynamic>> _recent = [];
  bool _loadingRecent = true;
  List<ListValue> _vendors = [];

  List<ListValue> _locations = [];
  List<ListValue> _categories = [];
  List<ListValue> _payments = [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _loadVendors();
    _loadLists();
  }

  Future<void> _loadLists() async {
    try {
      final results = await Future.wait([
        ref.read(listValuesProvider('cblocation').future),
        ref.read(listValuesProvider('cbcategory').future),
        ref.read(listValuesProvider('cbpaymentmethod').future),
      ]);
      if (mounted) {
        setState(() {
          _locations = results[0];
          _categories = results[1];
          _payments = results[2];
        });
      }
    } catch (_) {
      // Fall back to built-in Labels maps.
    }
  }

  Future<void> _loadRecent() async {
    setState(() => _loadingRecent = true);
    try {
      final api = ref.read(apiProvider);
      // NOTE: query on id, not date — the server's `matches` operation does
      // not work on date-type fields (date matches * returns 0 hits). Sorting
      // is handled by the search's <searchtype>sortby dateDown translation.
      final page = await api.search('cbexpense',
          terms: [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 20,
          sortBy: 'date desc');
      _recent = page.results;
    } catch (_) {
      _recent = [];
    }
    if (mounted) setState(() => _loadingRecent = false);
  }

  Future<void> _loadVendors() async {
    try {
      final api = ref.read(apiProvider);
      final page = await api.search('cbvendor',
          terms: [
            {'field': 'name', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 200,
          sortBy: 'name asc');
      _vendors = page.results
          .map((m) => ListValue(
              id: m['id'].toString(), label: m['name']?.toString() ?? ''))
          .toList();
    } catch (_) {
      _vendors = [];
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _amount.clear();
    _vendor.clear();
    _notes.clear();
    _quantity.clear();
    _unit.clear();
    setState(() {
      _date = DateTime.now();
      _location = 'main';
      _currency = 'GTQ';
      _category = null;
      _paymentMethod = 'cash';
      _receiptAssetId = null;
      _hasInvoice = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickReceipt() async {
    // On web, open the browser file picker and upload the photo as an
    // asset; elsewhere fall back to a manually typed asset id/URL.
    if (kIsWeb) {
      await _pickReceiptWeb();
    } else {
      _showManualReceipt();
    }
  }

  Future<void> _pickReceiptWeb() async {
    final PickedFile? picked;
    try {
      picked = await pickFile(accept: 'image/*');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(L.t('pickFileFailed'))));
      }
      return;
    }
    if (picked == null) return; // user cancelled
    try {
      final api = ref.read(apiProvider);
      final asset = await api.uploadReceipt(picked.bytes, picked.name);
      if (!mounted) return;
      setState(() => _receiptAssetId = asset.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(L.t('receipt')),
          backgroundColor: BakeryTheme.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${L.t('uploadFailed')} $e')));
      }
    }
  }

  void _showManualReceipt() {
    final controller = TextEditingController(text: _receiptAssetId ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.t('receipt')),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Asset id / URL'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () {
              final v = controller.text.trim();
              Navigator.pop(ctx);
              if (v.isNotEmpty) {
                setState(() {
                  _receiptAssetId = v;
                });
              }
            },
            child: Text(L.t('save')),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L.t('amountRequired'))));
      return;
    }
    if (_category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L.t('categoryRequired'))));
      return;
    }
    final userId = ref.read(userIdProvider);
    setState(() => _busy = true);
    try {
      final api = ref.read(apiProvider);
      final needsReview = _paymentMethod == 'pettycash';
      final expense = Expense(
        id: '',
        date: _date,
        location: _location,
        amount: amount,
        currency: _currency,
        category: _category!,
        vendor: _vendor.text.trim(),
        paymentMethod: _paymentMethod,
        paidBy: userId ?? '',
        receipt: _receiptAssetId ?? '',
        hasInvoice: _hasInvoice,
        notes: _notes.text.trim(),
        quantity: double.tryParse(_quantity.text) ?? 0,
        unit: _unit.text.trim(),
        needsReview: needsReview,
      );
      await api.save('cbexpense', '', expense.toMap());

      // Remember the vendor for autocomplete + last-used.
      final vname = _vendor.text.trim();
      if (vname.isNotEmpty) {
        await _rememberVendor(api, vname);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(needsReview ? L.t('pettyCashFlag') : L.t('saved'))));
      }
      _resetForm();
      _loadRecent();
      _loadVendors();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rememberVendor(MediaDbApi api, String name) async {
    try {
      final existing = await api.search('cbvendor',
          terms: [
            {'field': 'name', 'operation': 'exact', 'value': name}
          ],
          hitsPerPage: 1);
      if (existing.results.isNotEmpty) {
        final id = existing.results.first['id'].toString();
        await api.save('cbvendor', id, {
          'name': name,
          'lastused': serverDate(DateTime.now()),
        });
      } else {
        await api.save('cbvendor', '', {
          'name': name,
          'lastused': serverDate(DateTime.now()),
        });
      }
    } catch (_) {
      // Vendor bookkeeping is best-effort.
    }
  }

  Future<void> _editExpense(Map<String, dynamic> row) async {
    final id = row['id'].toString();
    final e = Expense.fromMap(id, row);
    if (!mounted) return;
    await showPanel<void>(
      context,
      builder: (ctx) => _ExpenseEditSheet(expense: e),
    );
    _loadRecent();
  }

  Future<void> _deleteExpense(Map<String, dynamic> row) async {
    final id = row['id'].toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.t('delete')),
        content: const Text('¿Eliminar este gasto?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L.t('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: BakeryTheme.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L.t('delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiProvider).delete('cbexpense', id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('deleted'))));
      }
      _loadRecent();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    }
  }

  void _duplicateLast() {
    if (_recent.isEmpty) return;
    final last = Expense.fromMap(_recent.first['id'].toString(), _recent.first);
    setState(() {
      _date = DateTime.now();
      _location = last.location;
      _amount.text = last.amount.toStringAsFixed(2);
      _currency = last.currency;
      _category = last.category;
      _vendor.text = last.vendor;
      _paymentMethod = last.paymentMethod;
      _hasInvoice = last.hasInvoice;
      _notes.text = last.notes;
      _quantity.text = last.quantity > 0 ? last.quantity.toString() : '';
      _unit.text = last.unit;
      _receiptAssetId = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.t('duplicateLast'))));
  }

  @override
  Widget build(BuildContext context) {
    final locations = _locations;
    final categories = _categories;
    final payments = _payments;
    final dateFmt = DateFormat('d MMM yyyy', L.lang);

    final desktop = isDesktop(context);
    final form = SubmitShortcut(
      onSubmit: _busy ? null : _save,
      child: _buildForm(locations, categories, payments, dateFmt),
    );
    final recent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              L.t('recentExpenses'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: BakeryTheme.brown,
              ),
            ),
            const Spacer(),
            if (_recent.isNotEmpty)
              Text('${_recent.length}',
                  style: const TextStyle(color: BakeryTheme.brownSoft)),
          ],
        ),
        const SizedBox(height: 8),
        if (_loadingRecent)
          const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ))
        else if (_recent.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(L.t('noExpenses'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: BakeryTheme.brownSoft)),
            ),
          )
        else if (desktop)
          _buildRecentTable()
        else
          ..._recent.map(_buildRecentTile),
      ],
    );

    return Scaffold(
      floatingActionButton: !desktop && _recent.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _duplicateLast,
              backgroundColor: BakeryTheme.terracotta,
              foregroundColor: Colors.white,
              icon: const Icon(Ph.copy),
              label: Text(L.t('duplicateLast')),
            )
          : null,
      body: PageBody(
        title: L.t('navExpenses'),
        compactBottom: 96,
        onRefresh: () async {
          await _loadRecent();
          await _loadVendors();
        },
        actions: [
          if (_recent.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _duplicateLast,
              icon: const Icon(Ph.copy),
              label: Text(L.t('duplicateLast')),
            ),
        ],
        children: [SplitView(leftWidth: 360, left: form, right: recent)],
      ),
    );
  }

  Widget _buildRecentTable() {
    final fmt = DateFormat('d MMM', L.lang);
    return TableCard(
      columns: [
        DataColumn(label: Text(L.t('date'))),
        DataColumn(label: Text(L.t('vendor'))),
        DataColumn(label: Text(L.t('location'))),
        DataColumn(label: Text(L.t('amount')), numeric: true),
        DataColumn(label: Text(L.t('status'))),
        const DataColumn(label: SizedBox.shrink()),
      ],
      rows: [
        for (final row in _recent)
          () {
            final e = Expense.fromMap(row['id'].toString(), row);
            return DataRow(
              onSelectChanged: (_) => _editExpense(row),
              cells: [
                DataCell(Text(fmt.format(e.date))),
                // Vendor over category keeps the row narrow enough for a
                // laptop window.
                DataCell(ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.vendor.isEmpty ? '—' : e.vendor,
                          overflow: TextOverflow.ellipsis),
                      Text(Labels.pick(Labels.category, e.category),
                          style: const TextStyle(
                              fontSize: 11, color: BakeryTheme.brownSoft)),
                    ],
                  ),
                )),
                DataCell(Text(Labels.pick(Labels.location, e.location))),
                DataCell(Text(
                  '\$${e.amount.toStringAsFixed(2)} ${e.currency}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                )),
                DataCell(Text(
                  [
                    if (e.receipt.isEmpty) L.t('noReceipt'),
                    if (e.needsReview) L.t('needsReview'),
                  ].join('\n'),
                  style: TextStyle(
                      color: e.needsReview
                          ? BakeryTheme.amber
                          : BakeryTheme.brownSoft),
                )),
                DataCell(_rowMenu(row)),
              ],
            );
          }(),
      ],
    );
  }

  Widget _buildForm(List<ListValue> locations,
      List<ListValue> categories, List<ListValue> payments, DateFormat dateFmt) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(L.t('newExpense'),
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: BakeryTheme.brown)),
              const SizedBox(height: 16),
              // Date
              InkWell(
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: L.t('date'),
                    prefixIcon: const Icon(Ph.calendarBlank),
                  ),
                  child: Text(dateFmt.format(_date)),
                ),
              ),
              const SizedBox(height: 12),
              // Location
              DropdownButtonFormField<String>(
                value: _location,
                decoration: InputDecoration(
                  labelText: L.t('location'),
                  prefixIcon: const Icon(Ph.storefront),
                ),
                items: (locations.isEmpty
                        ? Labels.location.keys
                            .map((id) => ListValue(id: id, label: Labels.pick(Labels.location, id)))
                            .toList()
                        : locations)
                    .map((l) => DropdownMenuItem(value: l.id, child: Text(l.label)))
                    .toList(),
                onChanged: (v) => setState(() => _location = v ?? 'main'),
              ),
              const SizedBox(height: 12),
              // Amount + currency
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _amount,
                      decoration: InputDecoration(
                        labelText: L.t('amount'),
                        prefixIcon: const Icon(Ph.money),
                      ),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) {
                        final a = double.tryParse((v ?? '').replaceAll(',', '.'));
                        if (a == null || a <= 0) return L.t('amountRequired');
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      value: _currency,
                      decoration: InputDecoration(labelText: L.t('currency')),
                      items: const [
                        DropdownMenuItem(value: 'GTQ', child: Text('GTQ')),
                        DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                        DropdownMenuItem(value: 'MXN', child: Text('MXN')),
                      ],
                      onChanged: (v) => setState(() => _currency = v ?? 'GTQ'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Category
              DropdownButtonFormField<String>(
                value: _category,
                decoration: InputDecoration(
                  labelText: '${L.t('category')} *',
                  prefixIcon: const Icon(Ph.tag),
                ),
                items: (categories.isEmpty
                        ? Labels.category.keys
                            .map((id) =>
                                ListValue(id: id, label: Labels.pick(Labels.category, id)))
                            .toList()
                        : categories)
                    .map((l) => DropdownMenuItem(value: l.id, child: Text(l.label)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v),
                validator: (v) => v == null ? L.t('categoryRequired') : null,
              ),
              const SizedBox(height: 12),
              // Vendor autocomplete
              Autocomplete<String>(
                optionsBuilder: (textEditingValue) {
                  final q = textEditingValue.text.toLowerCase();
                  if (q.isEmpty) return _vendors.map((v) => v.label);
                  return _vendors
                      .where((v) => v.label.toLowerCase().contains(q))
                      .map((v) => v.label);
                },
                onSelected: (v) => _vendor.text = v,
                fieldViewBuilder:
                    (ctx, controller, focusNode, onFieldSubmitted) {
                  _vendor.text = controller.text;
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration: InputDecoration(
                      labelText: L.t('vendor'),
                      hintText: L.t('vendorHint'),
                      prefixIcon: const Icon(Ph.storefront),
                    ),
                    onChanged: (v) => _vendor.text = v,
                  );
                },
              ),
              const SizedBox(height: 12),
              // Payment method
              DropdownButtonFormField<String>(
                value: _paymentMethod,
                decoration: InputDecoration(
                  labelText: L.t('paymentMethod'),
                  prefixIcon: const Icon(Ph.creditCard),
                ),
                items: (payments.isEmpty
                        ? Labels.paymentMethod.keys
                            .map((id) => ListValue(
                                id: id, label: Labels.pick(Labels.paymentMethod, id)))
                            .toList()
                        : payments)
                    .map((l) => DropdownMenuItem(value: l.id, child: Text(l.label)))
                    .toList(),
                onChanged: (v) => setState(() => _paymentMethod = v ?? 'cash'),
              ),
              if (_paymentMethod == 'pettycash')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: BakeryTheme.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Ph.info, color: BakeryTheme.amber, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(L.t('pettyCashFlag'),
                              style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              // Receipt + invoice
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickReceipt,
                      icon: const Icon(Ph.receipt),
                      label: Text(_receiptAssetId == null
                          ? L.t('receipt')
                          : '✓'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilterChip(
                      label: Text(L.t('hasInvoice')),
                      selected: _hasInvoice,
                      onSelected: (v) => setState(() => _hasInvoice = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Quantity + unit (optional)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _quantity,
                      decoration: InputDecoration(labelText: L.t('quantity')),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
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
              // Notes
              TextField(
                controller: _notes,
                decoration: InputDecoration(
                  labelText: L.t('notes'),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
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
  }

  Widget _rowMenu(Map<String, dynamic> row) {
    return PopupMenuButton<String>(
      onSelected: (v) {
        if (v == 'edit') _editExpense(row);
        if (v == 'delete') _deleteExpense(row);
      },
      itemBuilder: (ctx) => [
        PopupMenuItem(value: 'edit', child: Text(L.t('edit'))),
        PopupMenuItem(value: 'delete', child: Text(L.t('delete'))),
      ],
    );
  }

  Widget _buildRecentTile(Map<String, dynamic> row) {
    final e = Expense.fromMap(row['id'].toString(), row);
    final fmt = DateFormat('d MMM', L.lang);
    final cat = Labels.pick(Labels.category, e.category);
    final loc = Labels.pick(Labels.location, e.location);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: BakeryTheme.crust,
          child: Text(
            cat.isEmpty ? '?' : cat.substring(0, 1).toUpperCase(),
            style: const TextStyle(color: BakeryTheme.brown),
          ),
        ),
        title: Text(
          '${e.vendor.isEmpty ? cat : e.vendor} · \$${e.amount.toStringAsFixed(2)} ${e.currency}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${fmt.format(e.date)} · $loc'
          '${e.receipt.isEmpty ? ' · ${L.t('noReceipt')}' : ''}'
          '${e.needsReview ? ' · ${L.t('needsReview')}' : ''}',
          style: TextStyle(
            color: e.needsReview ? BakeryTheme.amber : BakeryTheme.brownSoft,
            fontSize: 13,
          ),
        ),
        trailing: _rowMenu(row),
        onTap: () => _editExpense(row),
      ),
    );
  }
}

/// Bottom sheet for editing an existing expense.
class _ExpenseEditSheet extends ConsumerStatefulWidget {
  final Expense expense;
  const _ExpenseEditSheet({required this.expense});

  @override
  ConsumerState<_ExpenseEditSheet> createState() => _ExpenseEditSheetState();
}

class _ExpenseEditSheetState extends ConsumerState<_ExpenseEditSheet> {
  late final _formKey = GlobalKey<FormState>();
  late final _amount =
      TextEditingController(text: widget.expense.amount.toStringAsFixed(2));
  late final _vendor = TextEditingController(text: widget.expense.vendor);
  late final _notes = TextEditingController(text: widget.expense.notes);
  late DateTime _date = widget.expense.date;
  late String _location = widget.expense.location;
  late String _category = widget.expense.category;
  late String _paymentMethod = widget.expense.paymentMethod;
  late bool _hasInvoice = widget.expense.hasInvoice;
  bool _busy = false;

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) return;
    setState(() => _busy = true);
    try {
      final e = widget.expense
        ..date = _date
        ..location = _location
        ..amount = amount
        ..category = _category
        ..vendor = _vendor.text.trim()
        ..paymentMethod = _paymentMethod
        ..hasInvoice = _hasInvoice
        ..notes = _notes.text.trim();
      await ref.read(apiProvider).save('cbexpense', e.id, e.toMap());
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('saved'))));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $err')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', L.lang);
    final categories = <ListValue>[];
    final payments = <ListValue>[];

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(L.t('editExpense'),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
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
                decoration: InputDecoration(labelText: L.t('location')),
                // Include the saved value even if it is not a known location:
                // a dropdown asserts when its value has no matching item.
                items: {...Labels.location.keys, _location}
                    .map((id) => DropdownMenuItem(
                        value: id,
                        child: Text(Labels.pick(Labels.location, id))))
                    .toList(),
                onChanged: (v) => setState(() => _location = v ?? 'main'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                decoration: InputDecoration(labelText: L.t('amount')),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: InputDecoration(labelText: L.t('category')),
                items: (categories.isEmpty
                        ? Labels.category.keys.toList()
                        : categories.map((l) => l.id).toList())
                    .map((id) => DropdownMenuItem(
                        value: id,
                        child: Text(Labels.pick(Labels.category, id))))
                    .toList(),
                onChanged: (v) => setState(() => _category = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _vendor,
                decoration: InputDecoration(labelText: L.t('vendor')),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _paymentMethod,
                decoration:
                    InputDecoration(labelText: L.t('paymentMethod')),
                items: (payments.isEmpty
                        ? Labels.paymentMethod.keys.toList()
                        : payments.map((l) => l.id).toList())
                    .map((id) => DropdownMenuItem(
                        value: id,
                        child: Text(Labels.pick(Labels.paymentMethod, id))))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _paymentMethod = v ?? 'cash'),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                value: _hasInvoice,
                onChanged: (v) => setState(() => _hasInvoice = v ?? false),
                title: Text(L.t('hasInvoice')),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notes,
                decoration: InputDecoration(labelText: L.t('notes')),
                maxLines: 3,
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
  }
}
