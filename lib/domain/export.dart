/// Text the app hands out: a closing message for the owner and a CSV of
/// every closed day for the accountant. Nothing is sent; the user copies it.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'book.dart';
import 'money.dart';
import 'tally.dart';

String statusWord(GapStatus s) => switch (s) {
  GapStatus.notCounted => 'Not counted',
  GapStatus.balanced => 'Balanced',
  GapStatus.short => 'Short',
  GapStatus.over => 'Over',
};

/// Human label for each section, in the market's own words.
String sectionTitle(Section s, Market m) => switch (s) {
  Section.digital => 'Paid by ${m.digitalLabel}',
  Section.credit => 'Given on credit (${m.creditWord})',
  Section.collections => 'Old ${m.creditWord} collected in cash',
  Section.cashIn => 'Other cash put in',
  Section.purchases => 'Stock purchases paid in cash',
  Section.expenses => 'Shop expenses paid in cash',
  Section.drawings => 'Owner took for personal use',
  Section.deposits => 'Sent to bank / safe',
};

/// A plain message the closer can send the owner from any chat app.
String closingMessage(ClosedDay c, Market m) {
  final t = c.tally;
  final r = c.result(m);
  String f(int v) => formatAmount(v, m);
  final b = StringBuffer()
    ..writeln(
      'Din-Close ${t.day}${t.closedBy.isEmpty ? '' : ' — ${t.closedBy}'}',
    )
    ..writeln('Opening cash: ${f(t.opening)}')
    ..writeln('Total sales: ${f(t.totalSales)}');
  for (final s in Section.values) {
    final v = t.totalOf(s);
    if (v != 0) {
      b.writeln('${s.sign > 0 ? '+' : '−'} ${sectionTitle(s, m)}: ${f(v)}');
    }
  }
  b
    ..writeln('Cash sales: ${f(r.cashSales)}')
    ..writeln('Expected in drawer: ${f(r.expected)}')
    ..writeln('Counted: ${f(r.counted ?? 0)}');
  final gap = r.gap ?? 0;
  b.writeln(switch (r.status) {
    GapStatus.short => 'SHORT by ${f(-gap)}',
    GapStatus.over => 'OVER by ${f(gap)}',
    _ =>
      gap == 0 ? 'Balanced' : 'Balanced (off by ${f(gap)}, within tolerance)',
  });
  if (c.takenOutAfterClose != 0) {
    b.writeln('Taken out after count: ${f(c.takenOutAfterClose)}');
  }
  b.write('Left for tomorrow: ${f(c.carryForward)}');
  if (t.note.trim().isNotEmpty) b.write('\nNote: ${t.note.trim()}');
  return b.toString();
}

const List<String> csvHeader = [
  'date',
  'closed_by',
  'currency',
  'opening',
  'total_sales',
  'digital',
  'credit',
  'cash_sales',
  'credit_collected',
  'cash_in',
  'purchases',
  'expenses',
  'owner_drawings',
  'to_bank_or_safe',
  'expected',
  'counted',
  'gap',
  'status',
  'carry_forward',
  'note',
];

/// One row per closed day, oldest first; amounts as plain decimals.
String closedDaysCsv(List<ClosedDay> closed, Market m) {
  final rows = <List<String>>[csvHeader];
  for (final c in closed.reversed) {
    final t = c.tally;
    final r = c.result(m);
    rows.add([
      t.day,
      t.closedBy,
      m.code,
      amountToCsv(t.opening),
      amountToCsv(t.totalSales),
      amountToCsv(t.totalOf(Section.digital)),
      amountToCsv(t.totalOf(Section.credit)),
      amountToCsv(r.cashSales),
      amountToCsv(t.totalOf(Section.collections)),
      amountToCsv(t.totalOf(Section.cashIn)),
      amountToCsv(t.totalOf(Section.purchases)),
      amountToCsv(t.totalOf(Section.expenses)),
      amountToCsv(t.totalOf(Section.drawings)),
      amountToCsv(t.totalOf(Section.deposits)),
      amountToCsv(r.expected),
      amountToCsv(r.counted ?? 0),
      amountToCsv(r.gap ?? 0),
      statusWord(r.status),
      amountToCsv(c.carryForward),
      t.note,
    ]);
  }
  return rows.map((r) => r.map(_cell).join(',')).join('\n');
}

/// Quotes a CSV cell when needed, and defuses spreadsheet formulas in free
/// text (a note starting with `=` must not run in Excel).
String _cell(String v) {
  var s = v;
  if (s.isNotEmpty && '=+-@'.contains(s[0]) && double.tryParse(s) == null) {
    s = "'$s";
  }
  if (s.contains(RegExp('[",\n\r]'))) s = '"${s.replaceAll('"', '""')}"';
  return s;
}
