import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

/// Simple stock tracker (stage 6): items with current stock + low-stock
/// alerts, and a movement log (in/out/adjustment). Manager/owner only.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  List<InventoryItem> _items = [];
  List<InventoryMove> _moves = [];
  bool _loading = true;
  String? _error;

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
      final itemPage = await api.search('cbinventoryitem',
          terms: const [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 1000);
      final movePage = await api.search('cbinventorymove',
          terms: const [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 50,
          sortBy: 'date desc');
      if (!mounted) return;
      setState(() {
        _items = itemPage.results
            .map((m) => InventoryItem.fromMap(m['id'].toString(), m))
            .toList();
        _moves = movePage.results
            .map((m) => InventoryMove.fromMap(m['id'].toString(), m))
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

  InventoryItem? _itemById(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<void> _editItem([InventoryItem? existing]) async {
    final saved = await showPanel<bool>(
      context,
      builder: (_) => _ItemSheet(item: existing),
    );
    if (saved == true) _load();
  }

  Future<void> _recordMove(InventoryItem item) async {
    final saved = await showPanel<bool>(
      context,
      builder: (_) => _MoveSheet(item: item),
    );
    if (saved == true) _load();
  }

  Future<void> _deleteItem(InventoryItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.t('deleteItemQ')),
        content: Text(item.name),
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
    try {
      await ref.read(apiProvider).delete('cbinventoryitem', item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(L.t('itemDeleted')),
            backgroundColor: BakeryTheme.green,
          ),
        );
      }
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Ph.cloudSlash,
                  size: 48, color: BakeryTheme.brownSoft),
              const SizedBox(height: 12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: BakeryTheme.brownSoft)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Ph.arrowClockwise),
                label: Text(L.t('retry')),
                onPressed: _load,
              ),
            ],
          ),
        ),
      );
    }

    final low = _items.where((i) => i.isLow).toList();
    final desktop = isDesktop(context);

    final stock = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (low.isNotEmpty) ...[
          Card(
            color: BakeryTheme.amber.withValues(alpha: 0.15),
            elevation: 0, // a shadow would show through the tint
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Ph.warning, color: BakeryTheme.amber, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${low.length} ${L.t('alertLowStock').toLowerCase()}: '
                      '${low.map((i) => i.name).join(', ')}',
                      style: const TextStyle(
                          fontSize: 13, color: BakeryTheme.brown),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Ph.package,
                      size: 48, color: BakeryTheme.brownSoft),
                  const SizedBox(height: 12),
                  Text(L.t('noItems'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: BakeryTheme.brownSoft)),
                ],
              ),
            ),
          )
        else if (desktop)
          _itemTable()
        else
          for (final item in _items) _itemCard(item),
      ],
    );

    final moves = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_moves.isNotEmpty) ...[
          Text(L.t('recentMoves'),
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: BakeryTheme.brown)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < _moves.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _moveTile(_moves[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: desktop
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _editItem(),
              backgroundColor: BakeryTheme.terracotta,
              foregroundColor: Colors.white,
              icon: const Icon(Ph.plus),
              label: Text(L.t('addItem')),
            ),
      body: PageBody(
        title: L.t('navInventory'),
        onRefresh: _load,
        compactBottom: 88,
        actions: [
          ElevatedButton.icon(
            onPressed: () => _editItem(),
            icon: const Icon(Ph.plus),
            label: Text(L.t('addItem')),
          ),
        ],
        children: [SplitView(rightWidth: 340, left: stock, right: moves)],
      ),
    );
  }

  Widget _itemTable() {
    return TableCard(
      columns: [
        DataColumn(label: Text(L.t('itemName'))),
        DataColumn(label: Text(L.t('currentStock')), numeric: true),
        DataColumn(label: Text(L.t('location'))),
        DataColumn(label: Text(L.t('status'))),
        const DataColumn(label: SizedBox.shrink()),
      ],
      rows: [
        for (final item in _items)
          DataRow(
            onSelectChanged: (_) => _showItemDetail(item),
            cells: [
              DataCell(Text(item.name,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
              DataCell(Text('${_fmt(item.currentStock)} ${item.unit}')),
              DataCell(Text(Labels.pick(Labels.location, item.location))),
              DataCell(item.isLow
                  ? Text(L.t('lowStock'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: BakeryTheme.red))
                  : const SizedBox.shrink()),
              DataCell(Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: L.t('recordMove'),
                    icon: const Icon(Ph.plusCircle,
                        size: 18, color: BakeryTheme.terracotta),
                    onPressed: () => _recordMove(item),
                  ),
                  IconButton(
                    tooltip: L.t('editItem'),
                    icon: const Icon(Ph.pencilSimple, size: 18),
                    onPressed: () => _editItem(item),
                  ),
                  IconButton(
                    tooltip: L.t('delete'),
                    icon: const Icon(Ph.trash,
                        size: 18, color: BakeryTheme.red),
                    onPressed: () => _deleteItem(item),
                  ),
                ],
              )),
            ],
          ),
      ],
    );
  }

  Widget _itemCard(InventoryItem item) {
    final low = item.isLow;
    return Card(
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor:
              low ? BakeryTheme.red.withValues(alpha: 0.15) : BakeryTheme.crust,
          child: Icon(
            low ? Ph.warning : Ph.package,
            color: low ? BakeryTheme.red : BakeryTheme.terracotta,
          ),
        ),
        title: Text(item.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Row(
          children: [
            Text(
              '${_fmt(item.currentStock)} ${item.unit}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: low ? BakeryTheme.red : BakeryTheme.brown,
              ),
            ),
            const SizedBox(width: 8),
            if (low)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: BakeryTheme.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(L.t('lowStock'),
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: BakeryTheme.red)),
              ),
            const SizedBox(width: 8),
            Text(Labels.pick(Labels.location, item.location),
                style: const TextStyle(
                    fontSize: 12, color: BakeryTheme.brownSoft)),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Ph.plusCircle,
              color: BakeryTheme.terracotta),
          tooltip: L.t('recordMove'),
          onPressed: () => _recordMove(item),
        ),
        onTap: () => _showItemDetail(item),
        onLongPress: () => _deleteItem(item),
      ),
    );
  }

  void _showItemDetail(InventoryItem item) {
    showPanel<void>(
      context,
      width: 440,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(item.name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  icon: const Icon(Ph.pencilSimple,
                      color: BakeryTheme.terracotta),
                  tooltip: L.t('editItem'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _editItem(item);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            _detailRow(L.t('currentStock'),
                '${_fmt(item.currentStock)} ${item.unit}'),
            _detailRow(L.t('lowStockThreshold'),
                '${_fmt(item.lowStockThreshold)} ${item.unit}'),
            _detailRow(L.t('unitCost'),
                NumberFormat.currency(symbol: r'$', decimalDigits: 2)
                    .format(item.cost)),
            _detailRow(L.t('location'),
                Labels.pick(Labels.location, item.location)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _recordMove(item);
                    },
                    icon: const Icon(Ph.arrowsDownUp),
                    label: Text(L.t('recordMove')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BakeryTheme.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13, color: BakeryTheme.brownSoft)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: BakeryTheme.brown)),
        ],
      ),
    );
  }

  Widget _moveTile(InventoryMove move) {
    final item = _itemById(move.item);
    final positive = move.quantityChange >= 0;
    return ListTile(
      dense: true,
      leading: Icon(
        positive ? Ph.arrowDown : Ph.arrowUp,
        color: positive ? BakeryTheme.green : BakeryTheme.red,
        size: 20,
      ),
      title: Text(
        item?.name ?? L.t('unknownItem'),
        style: const TextStyle(fontSize: 14),
      ),
      subtitle: Text(
        '${DateFormat.yMMMd(L.lang == L.es ? 'es' : 'en').format(move.date)}'
        ' · ${Labels.pick(Labels.movementType, move.moveType)}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Text(
        '${positive ? '+' : ''}${_fmt(move.quantityChange)} ${item?.unit ?? ''}',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: positive ? BakeryTheme.green : BakeryTheme.red,
        ),
      ),
    );
  }

  static String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(1);
  }
}

// ------------------------------------------------------------- item editor

class _ItemSheet extends ConsumerStatefulWidget {
  final InventoryItem? item;
  const _ItemSheet({this.item});

  @override
  ConsumerState<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends ConsumerState<_ItemSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.item?.name ?? '');
  late final TextEditingController _unit =
      TextEditingController(text: widget.item?.unit ?? 'pza');
  late final TextEditingController _stock =
      TextEditingController(text: widget.item == null ? '0' : _num(widget.item!.currentStock));
  late final TextEditingController _threshold =
      TextEditingController(text: _num(widget.item?.lowStockThreshold ?? 0));
  late final TextEditingController _cost =
      TextEditingController(text: _num(widget.item?.cost ?? 0));
  late String _location = widget.item?.location ?? 'main';
  bool _busy = false;

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _stock.dispose();
    _threshold.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.t('required'))),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final item = InventoryItem(
        id: widget.item?.id ?? '',
        name: name,
        unit: _unit.text.trim().isEmpty ? 'pza' : _unit.text.trim(),
        currentStock: double.tryParse(_stock.text.replaceAll(',', '.')) ?? 0,
        lowStockThreshold:
            double.tryParse(_threshold.text.replaceAll(',', '.')) ?? 0,
        cost: double.tryParse(_cost.text.replaceAll(',', '.')) ?? 0,
        location: _location,
      );
      await ref.read(apiProvider).save(
          'cbinventoryitem', widget.item?.id ?? '', item.toMap());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red),
        );
      }
    }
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
            Text(widget.item == null ? L.t('addItem') : L.t('editItem'),
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: L.t('itemName')),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _unit,
                    decoration: InputDecoration(labelText: L.t('unit')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _location,
                    decoration:
                        InputDecoration(labelText: L.t('location')),
                    items: Labels.location.entries
                        .map((e) => DropdownMenuItem<String>(
                            value: e.key,
                            child: Text(Labels.pick(Labels.location, e.key))))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _location = v ?? 'main'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stock,
                    decoration:
                        InputDecoration(labelText: L.t('currentStock')),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _threshold,
                    decoration: InputDecoration(
                        labelText: L.t('lowStockThreshold')),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cost,
              decoration: InputDecoration(labelText: L.t('unitCost')),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: BakeryTheme.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text(L.t('save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------- move recorder

class _MoveSheet extends ConsumerStatefulWidget {
  final InventoryItem item;
  const _MoveSheet({required this.item});

  @override
  ConsumerState<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends ConsumerState<_MoveSheet> {
  final _quantity = TextEditingController(text: '1');
  final _notes = TextEditingController();
  String _moveType = 'adjustment';
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _quantity.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final qty = double.tryParse(_quantity.text.replaceAll(',', '.'));
    if (qty == null || qty == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.t('required'))),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final api = ref.read(apiProvider);
      // 1. record the movement
      final move = InventoryMove(
        id: '',
        item: widget.item.id,
        date: _date,
        location: widget.item.location,
        quantityChange: qty,
        moveType: _moveType,
        notes: _notes.text.trim(),
      );
      await api.save('cbinventorymove', '', move.toMap());
      // 2. apply it to the item's current stock
      final updated = InventoryItem(
        id: widget.item.id,
        name: widget.item.name,
        unit: widget.item.unit,
        currentStock: widget.item.currentStock + qty,
        lowStockThreshold: widget.item.lowStockThreshold,
        cost: widget.item.cost,
        location: widget.item.location,
      );
      await api.save('cbinventoryitem', widget.item.id, updated.toMap());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: BakeryTheme.red),
        );
      }
    }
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
            Text('${L.t('recordMove')} · ${widget.item.name}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '${L.t('currentStock')}: ${widget.item.currentStock} '
              '${widget.item.unit}',
              style: const TextStyle(
                  fontSize: 13, color: BakeryTheme.brownSoft),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _quantity,
              decoration: InputDecoration(
                labelText: L.t('quantityChange'),
                helperText: L.t('quantityHelp'),
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _moveType,
              decoration:
                  InputDecoration(labelText: L.t('moveType')),
              items: Labels.movementType.entries
                  .map((e) => DropdownMenuItem<String>(
                      value: e.key,
                      child: Text(
                          Labels.pick(Labels.movementType, e.key))))
                  .toList(),
              onChanged: (v) =>
                  setState(() => _moveType = v ?? 'adjustment'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final p = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate:
                            DateTime.now().add(const Duration(days: 1)),
                      );
                      if (p != null) setState(() => _date = p);
                    },
                    icon: const Icon(Ph.calendarDots, size: 18),
                    label: Text(
                        DateFormat.yMMMd(
                                L.lang == L.es ? 'es' : 'en')
                            .format(_date)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              decoration: InputDecoration(labelText: L.t('notes')),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: BakeryTheme.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text(L.t('save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
