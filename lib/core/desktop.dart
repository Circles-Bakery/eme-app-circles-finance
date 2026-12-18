import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme/bakery_theme.dart';
import 'ph.dart';

/// The app is designed for desktop; below this window width it falls back to
/// the compact (phone) layout.
const double kDesktopBreakpoint = 900;

bool isDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

/// An editor or detail view: a centered dialog on desktop, a bottom sheet in
/// the compact layout.
Future<T?> showPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double width = 560,
}) {
  if (isDesktop(context)) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: builder(ctx),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: builder,
  );
}

/// Scrolling page body, centered and capped at [maxWidth]. On desktop it has
/// a header with [title], [actions] and a refresh button, since a mouse cannot
/// pull to refresh.
class PageBody extends StatelessWidget {
  final String? title;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double maxWidth;

  /// Extra room below the content in compact layout, for a floating button.
  final double compactBottom;

  const PageBody({
    super.key,
    this.title,
    this.actions = const [],
    required this.children,
    this.onRefresh,
    this.maxWidth = 1400,
    this.compactBottom = 24,
  });

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final list = LayoutBuilder(
      builder: (context, box) {
        final gutter = desktop ? 24.0 : 16.0;
        // Padding, not a constrained box, so the scrollbar stays at the edge.
        final side = box.maxWidth > maxWidth + gutter * 2
            ? (box.maxWidth - maxWidth) / 2
            : gutter;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, desktop ? 20 : 8, side,
              desktop ? 32 : compactBottom),
          children: [
            if (desktop && title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title!,
                          style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: BakeryTheme.brown)),
                    ),
                    for (final a in actions) ...[const SizedBox(width: 8), a],
                    if (onRefresh != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: L.t('refresh'),
                        icon: const Icon(Ph.arrowClockwise),
                        onPressed: onRefresh,
                      ),
                    ],
                  ],
                ),
              ),
            ...children,
          ],
        );
      },
    );
    if (onRefresh == null) return list;
    return RefreshIndicator(
      color: BakeryTheme.terracotta,
      onRefresh: onRefresh!,
      child: list,
    );
  }
}

/// Two panes side by side when there is room, stacked otherwise. Give one of
/// [leftWidth] / [rightWidth]; the other pane takes the remaining space.
class SplitView extends StatelessWidget {
  final Widget left;
  final Widget right;
  final double? leftWidth;
  final double? rightWidth;
  final double minWidth;

  const SplitView({
    super.key,
    required this.left,
    required this.right,
    this.leftWidth,
    this.rightWidth,
    this.minWidth = 960,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < minWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 16), right],
          );
        }
        Widget pane(Widget child, double? width) => width == null
            ? Expanded(child: child)
            : SizedBox(width: width, child: child);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pane(left, leftWidth),
            const SizedBox(width: 16),
            pane(right, rightWidth),
          ],
        );
      },
    );
  }
}

/// A [DataTable] in a card, stretched to the card's width and scrolling
/// sideways if the columns do not fit.
class TableCard extends StatelessWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;

  const TableCard({super.key, required this.columns, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              columnSpacing: 16,
              horizontalMargin: 16,
              headingTextStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: BakeryTheme.brownSoft),
              dataTextStyle:
                  const TextStyle(fontSize: 13, color: BakeryTheme.brown),
              columns: columns,
              rows: rows,
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs [onSubmit] on Ctrl+Enter / Cmd+Enter from any field inside [child].
class SubmitShortcut extends StatelessWidget {
  final VoidCallback? onSubmit;
  final Widget child;

  const SubmitShortcut(
      {super.key, required this.onSubmit, required this.child});

  @override
  Widget build(BuildContext context) {
    void submit() => onSubmit?.call();
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): submit,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): submit,
      },
      child: child,
    );
  }
}
