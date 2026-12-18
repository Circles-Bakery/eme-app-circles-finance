import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/bakery_theme.dart';
import '../core/desktop.dart';
import '../core/ph.dart';

/// Manager/owner review queue: expenses flagged "needs review" (petty cash
/// and anything else marked for approval). Approving clears the flag and
/// records who approved and when.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _loading = true;
  String? _error;
  List<Expense> _pending = [];
  final Set<String> _busy = {}; // expense ids being approved right now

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
      final page = await api.search('cbexpense',
          terms: [
            {'field': 'needsreview', 'operation': 'exact', 'value': 'true'},
          ],
          hitsPerPage: 200,
          sortBy: 'date asc');
      if (!mounted) return;
      setState(() {
        _pending = page.results
            .map((m) => Expense.fromMap(m['id'].toString(), m))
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

  Future<void> _approve(Expense e) async {
    final api = ref.read(apiProvider);
    final userId = ref.read(userIdProvider);
    setState(() => _busy.add(e.id));
    try {
      e.needsReview = false;
      e.approvedBy = userId ?? '';
      e.approvedDate = DateTime.now();
      await api.save('cbexpense', e.id, e.toMap());
      if (!mounted) return;
      setState(() {
        _pending.removeWhere((x) => x.id == e.id);
        _busy.remove(e.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '${L.t('approved')}: \$${e.amount.toStringAsFixed(2)} ${e.currency}'),
          backgroundColor: BakeryTheme.green,
        ),
      );
    } catch (ex) {
      if (!mounted) return;
      setState(() => _busy.remove(e.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$ex'), backgroundColor: BakeryTheme.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', L.lang);
    final moneyFmt = NumberFormat.currency(locale: L.lang == L.es ? 'es_MX' : 'en_US', symbol: '\$');

    return PageBody(
      title: L.t('reviewTitle'),
      onRefresh: _load,
      children: [
          if (!isDesktop(context)) ...[
            Text(L.t('reviewTitle'),
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: BakeryTheme.brown)),
            const SizedBox(height: 4),
          ],
          Text(L.t('reviewHint'),
              style: const TextStyle(color: BakeryTheme.brownSoft, fontSize: 13)),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            Card(
              color: BakeryTheme.crust,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('$_error',
                        style: const TextStyle(color: BakeryTheme.red)),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: _load,
                      child: Text(L.t('retry')),
                    ),
                  ],
                ),
              ),
            )
          else if (_pending.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Icon(Ph.checkCircle,
                        size: 56, color: BakeryTheme.green),
                    const SizedBox(height: 12),
                    Text(L.t('nothingToReview'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: BakeryTheme.brown)),
                  ],
                ),
              ),
            )
          else
            // As many columns of approval cards as fit.
            LayoutBuilder(builder: (context, box) {
              final columns = (box.maxWidth / 420).floor().clamp(1, 3);
              final width = (box.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(
                spacing: 12,
                children: [
                  for (final e in _pending)
                    SizedBox(
                      width: width,
                      child: _buildCard(e, dateFmt, moneyFmt),
                    ),
                ],
              );
            }),
      ],
    );
  }

  Widget _buildCard(Expense e, DateFormat dateFmt, NumberFormat moneyFmt) {
    final cat = Labels.pick(Labels.category, e.category);
    final loc = Labels.pick(Labels.location, e.location);
    final pay = Labels.pick(Labels.paymentMethod, e.paymentMethod);
    final busy = _busy.contains(e.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: BakeryTheme.amber.withValues(alpha: 0.2),
                  child: Icon(Ph.piggyBank, color: BakeryTheme.amber),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.vendor.isEmpty ? cat : e.vendor,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${dateFmt.format(e.date)} · $loc · $cat',
                        style: const TextStyle(
                            color: BakeryTheme.brownSoft, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Text(
                  moneyFmt.format(e.amount),
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: BakeryTheme.terracotta),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(Ph.money, pay),
                if (e.isPettyCash)
                  _chip(Ph.warning, L.t('needsReview'),
                      color: BakeryTheme.amber),
                if (e.paidBy.isNotEmpty) _chip(Ph.user, e.paidBy),
                if (e.hasInvoice) _chip(Ph.receipt, L.t('hasInvoice')),
                if (e.receipt.isNotEmpty)
                  _chip(Ph.image, L.t('viewReceipt'),
                      onTap: () => _viewReceipt(e)),
                if (e.notes.isNotEmpty) _chip(Ph.notepad, e.notes),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: busy ? null : () => _approve(e),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Ph.check),
                label: Text(L.t('approve')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: BakeryTheme.green,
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

  Widget _chip(IconData icon, String label,
      {Color? color, VoidCallback? onTap}) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (color ?? BakeryTheme.brownSoft).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color ?? BakeryTheme.brownSoft),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 12, color: color ?? BakeryTheme.brown),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: chip,
    );
  }

  void _viewReceipt(Expense e) {
    final api = ref.read(apiProvider);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: InteractiveViewer(
                child: Image.network(
                  api.receiptUrl(e.receipt),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Center(
                    child: Text(L.t('noReceipt'),
                        style:
                            const TextStyle(color: BakeryTheme.brownSoft)),
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(L.t('close')),
            ),
          ],
        ),
      ),
    );
  }
}
