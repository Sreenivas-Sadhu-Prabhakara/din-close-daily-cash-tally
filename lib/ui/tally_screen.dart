import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/book.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/tally.dart';
import 'common.dart';
import 'history_screen.dart';
import 'scope.dart';
import 'settings_screen.dart';

/// The one-screen close: money in, money out, count the drawer, see the gap.
class TallyScreen extends StatelessWidget {
  const TallyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final book = store.book;
    final m = book.market;
    final d = store.draft;
    final r = book.draftResult;
    final gen = '${store.generation}';
    String f(int v) => formatAmount(v, m);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Din-Close'),
        actions: [
          IconButton(
            tooltip: 'Closed days',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                if (!store.isPersistent)
                  const WarningStrip(
                    'This phone gave the app no storage: it adds up, but '
                    'nothing will be kept after it closes.',
                  ),
                if (store.loadError != null)
                  WarningStrip(
                    '${store.loadError} A copy was kept; starting a new book.',
                  ),
                if (store.saveError != null) WarningStrip(store.saveError!),
                _ResultCard(result: r, market: m),
                const SizedBox(height: 12),
                _Card(
                  title: 'The day',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            d.day,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.event),
                          label: const Text('Change date'),
                          onPressed: () => _pickDate(context),
                        ),
                      ],
                    ),
                    if (book.closedOn(d.day) != null)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'This date is already closed. Closing it again '
                          'replaces that close.',
                        ),
                      ),
                    const SizedBox(height: 12),
                    _TextBox(
                      key: ValueKey('closedBy$gen'),
                      label: 'Closed by',
                      value: d.closedBy,
                      onChanged: store.setClosedBy,
                    ),
                  ],
                ),
                _Card(
                  title: 'Cash at opening and sales',
                  children: [
                    AmountField(
                      key: ValueKey('opening$gen'),
                      label: 'Opening cash in drawer',
                      value: d.opening,
                      onChanged: store.setOpening,
                    ),
                    const SizedBox(height: 12),
                    AmountField(
                      key: ValueKey('sales$gen'),
                      label: 'Total sales today',
                      helper:
                          'All sales from the bill book or notebook — cash, '
                          '${m.digitalLabel} and ${m.creditWord} together',
                      value: d.totalSales,
                      onChanged: store.setTotalSales,
                    ),
                  ],
                ),
                for (final s in Section.values)
                  _SectionCard(section: s, tally: d, market: m),
                _CountCard(key: ValueKey('count$gen'), market: m),
                _Card(
                  title: 'Note',
                  children: [
                    _TextBox(
                      key: ValueKey('note$gen'),
                      label: 'What happened today (optional)',
                      value: d.note,
                      maxLines: 3,
                      onChanged: store.setNote,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Close the day'),
                  onPressed: () => _close(context),
                ),
                const SizedBox(height: 8),
                Text(
                  'Cash sales ${f(r.cashSales)} · expected ${f(r.expected)}',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final store = StoreScope.read(context);
    final p = store.draft.day.split('-').map(int.parse).toList();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(p[0], p[1], p[2]),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) await store.setDay(picked);
  }

  Future<void> _close(BuildContext context) async {
    final store = StoreScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final count = store.draft.count;
    if (count == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Count the drawer before closing.')),
      );
      return;
    }
    var carry = count.total;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Close ${store.draft.day}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Counted ${formatAmount(count.total, store.market)}. How much '
              'stays in the drawer for tomorrow? The rest is recorded as '
              'taken out after the count.',
            ),
            const SizedBox(height: 12),
            AmountField(
              label: 'Left for tomorrow',
              value: carry,
              onChanged: (v) => carry = v,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close day'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final day = store.draft.day;
    final err = await store.closeDay(carryForward: carry);
    if (err != null) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final closed = store.book.closedOn(day)!;
    if (!context.mounted) return;
    await showClosingMessage(context, closed, store.market);
  }
}

/// Shows the message for the owner, with a copy button.
Future<void> showClosingMessage(BuildContext context, ClosedDay c, Market m) {
  final text = closingMessage(c, m);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('${c.day} closed'),
      content: SingleChildScrollView(child: SelectableText(text)),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Copy message'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.market});

  final TallyResult result;
  final Market market;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final r = result;
    String f(int v) => formatAmount(v, market);
    final gap = r.gap ?? 0;
    final headline = switch (r.status) {
      GapStatus.notCounted => 'Count the drawer to see the gap',
      GapStatus.balanced =>
        gap == 0 ? 'Balanced' : 'Balanced (off by ${f(gap)})',
      GapStatus.short => 'Short by ${f(-gap)}',
      GapStatus.over => 'Over by ${f(gap)}',
    };
    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SumRow('Expected in drawer', f(r.expected), strong: true),
            SumRow(
              'Counted',
              r.counted == null ? '—' : f(r.counted!),
              strong: true,
            ),
            const Divider(),
            Semantics(
              liveRegion: true,
              child: Text(
                headline,
                style: t.headlineMedium?.copyWith(
                  color: statusColor(r.status, scheme),
                ),
              ),
            ),
            for (final p in r.problems)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(p, style: TextStyle(color: scheme.error)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children, this.trailing});

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.section,
    required this.tally,
    required this.market,
  });

  final Section section;
  final DayTally tally;
  final Market market;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.read(context);
    final lines = tally.linesOf(section);
    final sign = section.sign > 0 ? '+' : '−';
    return _Card(
      title: '$sign ${sectionTitle(section, market)}',
      trailing: Text(
        formatAmount(tally.totalOf(section), market),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      children: [
        for (var i = 0; i < lines.length; i++)
          Row(
            children: [
              Expanded(
                child: Text(lines[i].label.isEmpty ? '—' : lines[i].label),
              ),
              Text(formatAmount(lines[i].amount, market)),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () => store.removeLine(section, i),
              ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text('Add ${_noun(section)}'),
            onPressed: () => _add(context),
          ),
        ),
      ],
    );
  }

  String _noun(Section s) => switch (s) {
    Section.digital => 'payment',
    Section.credit => 'customer',
    Section.collections => 'collection',
    Section.cashIn => 'cash in',
    Section.purchases => 'purchase',
    Section.expenses => 'expense',
    Section.drawings => 'drawing',
    Section.deposits => 'deposit',
  };

  Future<void> _add(BuildContext context) async {
    final store = StoreScope.read(context);
    var label = '';
    int? amount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sectionTitle(section, market)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                labelText:
                    section == Section.credit || section == Section.collections
                    ? 'Customer'
                    : 'What for',
              ),
              onChanged: (v) => label = v,
            ),
            const SizedBox(height: 12),
            AmountField(
              label: 'Amount',
              value: 0,
              onChanged: (v) => amount = v,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    final a = amount;
    if (ok == true && a != null && a > 0) {
      await store.addLine(section, label, a);
    }
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.market, super.key});

  final Market market;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final count = store.draft.count;
    final pieces = count?.pieces ?? const <int, int>{};
    return _Card(
      title: 'Count the drawer',
      trailing: Text(
        count == null ? 'Not counted' : formatAmount(count.total, market),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      children: [
        for (final den in market.denominations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(denominationLabel(den, market)),
                ),
                SizedBox(
                  width: 96,
                  child: PiecesField(
                    label: 'pcs',
                    value: pieces[den] ?? 0,
                    onChanged: (n) => store.setPieces(den, n),
                  ),
                ),
                Expanded(
                  child: Text(
                    formatAmount(den * (pieces[den] ?? 0), market),
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        AmountField(
          label: 'Other cash counted',
          helper: 'Loose coins, old notes, or the whole drawer as one figure',
          value: count?.other ?? 0,
          onChanged: store.setOtherCash,
        ),
        if (count != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: store.clearCount,
              child: const Text('Clear count'),
            ),
          ),
      ],
    );
  }
}

class _TextBox extends StatefulWidget {
  const _TextBox({
    required this.label,
    required this.value,
    required this.onChanged,
    this.maxLines = 1,
    super.key,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final int maxLines;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  late final TextEditingController _c = TextEditingController(
    text: widget.value,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    maxLines: widget.maxLines,
    decoration: InputDecoration(labelText: widget.label),
    onChanged: widget.onChanged,
  );
}
