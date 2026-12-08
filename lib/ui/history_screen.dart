import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/book.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/tally.dart';
import 'common.dart';
import 'scope.dart';
import 'tally_screen.dart';

/// Closed days, and how the drawer has gone over the last week and month.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final book = store.book;
    final m = book.market;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Closed days'),
        actions: [
          IconButton(
            tooltip: 'Copy all as CSV',
            icon: const Icon(Icons.copy_all),
            onPressed: book.closed.isEmpty
                ? null
                : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(
                      ClipboardData(text: closedDaysCsv(book.closed, m)),
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Copied ${book.closed.length} days as CSV.',
                        ),
                      ),
                    );
                  },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (book.closed.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No day closed yet. Close tonight from the main screen.',
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                for (final n in const [7, 30])
                  _SummaryCard(
                    days: n,
                    summary: summarize(
                      book.closed,
                      m,
                      from: windowStart(store.today, n),
                      to: store.today,
                    ),
                    market: m,
                  ),
                for (final c in book.closed)
                  Builder(
                    builder: (context) {
                      final r = c.result(m);
                      final gap = r.gap ?? 0;
                      return Card(
                        child: ListTile(
                          title: Text(c.day),
                          subtitle: Text(
                            'Expected ${formatAmount(r.expected, m)} · '
                            'counted ${formatAmount(r.counted ?? 0, m)}'
                            '${c.tally.closedBy.isEmpty ? '' : ' · ${c.tally.closedBy}'}',
                          ),
                          trailing: Text(
                            r.status == GapStatus.balanced
                                ? 'Balanced'
                                : '${statusWord(r.status)} '
                                      '${formatAmount(gap.abs(), m)}',
                            style: TextStyle(
                              color: statusColor(r.status, scheme),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DayScreen(day: c.day),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.days,
    required this.summary,
    required this.market,
  });

  final int days;
  final LeakageSummary summary;
  final Market market;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    String f(int v) => formatAmount(v, market);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Last $days days · ${s.days} closed',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SumRow('Days short', '${s.shortDays}'),
            SumRow('Total short', f(s.totalShort)),
            SumRow('Worst single day', f(s.largestShort)),
            SumRow('Days over', '${s.overDays}'),
            SumRow('Total over', f(s.totalOver)),
            SumRow('Net', f(s.net), strong: true),
            SumRow('Owner took for personal use', f(s.drawings)),
          ],
        ),
      ),
    );
  }
}

/// One closed day in full.
class DayScreen extends StatelessWidget {
  const DayScreen({required this.day, super.key});

  final String day;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final m = store.market;
    final c = store.book.closedOn(day);
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This day is no longer in the book.')),
      );
    }
    final t = c.tally;
    final r = c.result(m);
    String f(int v) => formatAmount(v, m);
    return Scaffold(
      appBar: AppBar(
        title: Text(day),
        actions: [
          IconButton(
            tooltip: 'Message for the owner',
            icon: const Icon(Icons.message_outlined),
            onPressed: () => showClosingMessage(context, c, m),
          ),
          IconButton(
            tooltip: 'Delete this day',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SumRow('Opening cash', f(t.opening)),
          SumRow('Total sales', f(t.totalSales)),
          for (final s in Section.values)
            for (final l in t.linesOf(s))
              SumRow(
                '${s.sign > 0 ? '+' : '−'} ${sectionTitle(s, m)}'
                '${l.label.isEmpty ? '' : ': ${l.label}'}',
                f(l.amount),
              ),
          const Divider(),
          SumRow('Cash sales', f(r.cashSales)),
          SumRow('Expected in drawer', f(r.expected), strong: true),
          SumRow('Counted', f(r.counted ?? 0), strong: true),
          SumRow(statusWord(r.status), f(r.gap ?? 0), strong: true),
          SumRow('Taken out after count', f(c.takenOutAfterClose)),
          SumRow('Left for tomorrow', f(c.carryForward)),
          SumRow('Allowed difference that night', f(c.tolerance)),
          if (t.closedBy.isNotEmpty) SumRow('Closed by', t.closedBy),
          if (t.note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Note: ${t.note}'),
          ],
          for (final p in r.problems) ...[
            const SizedBox(height: 12),
            Text(
              p,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final store = StoreScope.read(context);
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $day?'),
        content: const Text(
          'The close for this day is removed from the book. This cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await store.deleteClosed(day);
    nav.pop();
  }
}
