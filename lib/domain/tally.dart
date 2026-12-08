/// The day's tally: what should be in the drawer, what is, and the gap.
///
/// ```text
/// cash sales     = total sales − paid by UPI/GCash/Maya − given on credit
/// expected cash  = opening cash + cash sales
///                + old credit collected in cash + other cash put in
///                − cash purchases − cash expenses
///                − owner's personal drawings − cash sent to bank/safe
/// gap            = counted cash − expected cash   (negative = short)
/// ```
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';

/// The lines of the day that move cash, or explain why cash did not move.
enum Section {
  /// Part of total sales paid straight to the shop's UPI / GCash / Maya.
  /// That money is in the phone, not the drawer.
  digital(sign: -1, partOfSales: true),

  /// Part of total sales given on credit (udhaar / utang). No money came in.
  credit(sign: -1, partOfSales: true),

  /// Old credit a customer paid back in cash today.
  collections(sign: 1),

  /// Other cash put into the drawer: change brought from home or the bank.
  cashIn(sign: 1),

  /// Stock bought and paid from the drawer.
  purchases(sign: -1),

  /// Shop running costs paid from the drawer: tea, transport, wages, bills.
  expenses(sign: -1),

  /// Cash the owner or family took for personal use. Kept apart from shop
  /// expenses so the books show the shop's real costs.
  drawings(sign: -1),

  /// Cash moved out to the bank or the safe during the day.
  deposits(sign: -1);

  const Section({required this.sign, this.partOfSales = false});

  /// +1 adds to the expected drawer, −1 takes away from it.
  final int sign;

  /// Digital and credit are slices of total sales, not separate money.
  final bool partOfSales;

  static Section? byName(String name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}

/// One line in a section: "Milk supplier", ₹1,200.
class Line {
  const Line(this.label, this.amount);

  final String label;

  /// Minor units, always ≥ 0. The section decides the sign.
  final int amount;

  Map<String, Object?> toJson() => {'label': label, 'amount': amount};

  factory Line.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('line is not an object');
    final amount = json['amount'];
    if (amount is! int || amount < 0 || amount > maxAmount) {
      throw const FormatException('line amount is not a valid amount');
    }
    final label = json['label'];
    return Line(label is String ? label : '', amount);
  }

  @override
  bool operator ==(Object other) =>
      other is Line && other.label == label && other.amount == amount;

  @override
  int get hashCode => Object.hash(label, amount);
}

/// The drawer count: pieces of each note and coin plus anything counted as a
/// lump (loose coins, a ₹2000 note, a bundle already counted).
class DrawerCount {
  const DrawerCount({this.pieces = const {}, this.other = 0});

  /// Denomination in minor units → number of pieces.
  final Map<int, int> pieces;

  /// Minor units counted any other way.
  final int other;

  int get total {
    var t = other;
    pieces.forEach((value, n) => t += value * n);
    return t;
  }

  DrawerCount withPieces(int denomination, int n) {
    final next = Map<int, int>.of(pieces);
    if (n <= 0) {
      next.remove(denomination);
    } else {
      next[denomination] = n;
    }
    return DrawerCount(pieces: next, other: other);
  }

  DrawerCount withOther(int minor) => DrawerCount(pieces: pieces, other: minor);

  Map<String, Object?> toJson() => {
    'pieces': {for (final e in pieces.entries) '${e.key}': e.value},
    'other': other,
  };

  factory DrawerCount.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('count is not an object');
    final raw = json['pieces'];
    final pieces = <int, int>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        final value = int.tryParse('$k');
        if (value == null || value <= 0 || v is! int || v < 0) {
          throw const FormatException('count has a bad denomination');
        }
        if (v > 0) pieces[value] = v;
      });
    }
    final other = json['other'];
    if (other is! int || other < 0) {
      throw const FormatException('count has a bad "other" amount');
    }
    return DrawerCount(pieces: pieces, other: other);
  }
}

/// One day's figures as typed in — today's draft, or a closed day.
class DayTally {
  const DayTally({
    required this.day,
    this.opening = 0,
    this.totalSales = 0,
    this.lines = const {},
    this.count,
    this.closedBy = '',
    this.note = '',
  });

  /// `yyyy-mm-dd`.
  final String day;

  /// Cash in the drawer when the shop opened (the float).
  final int opening;

  /// All sales of the day, however paid — from the bill book, POS or notebook.
  final int totalSales;

  final Map<Section, List<Line>> lines;

  /// Null until someone has counted the drawer. A count of zero is a real
  /// count (an empty drawer), so "not counted" cannot be zero.
  final DrawerCount? count;

  /// Who closed the shop tonight.
  final String closedBy;

  /// What happened, in the closer's words — especially when there is a gap.
  final String note;

  List<Line> linesOf(Section s) => lines[s] ?? const [];

  int totalOf(Section s) => linesOf(s).fold(0, (t, l) => t + l.amount);

  DayTally copyWith({
    String? day,
    int? opening,
    int? totalSales,
    Map<Section, List<Line>>? lines,
    DrawerCount? count,
    bool clearCount = false,
    String? closedBy,
    String? note,
  }) => DayTally(
    day: day ?? this.day,
    opening: opening ?? this.opening,
    totalSales: totalSales ?? this.totalSales,
    lines: lines ?? this.lines,
    count: clearCount ? null : (count ?? this.count),
    closedBy: closedBy ?? this.closedBy,
    note: note ?? this.note,
  );

  DayTally withLine(Section s, Line line) => copyWith(
    lines: {
      ...lines,
      s: [...linesOf(s), line],
    },
  );

  DayTally withoutLine(Section s, int index) {
    final next = [...linesOf(s)]..removeAt(index);
    return copyWith(lines: {...lines, s: next});
  }

  Map<String, Object?> toJson() => {
    'day': day,
    'opening': opening,
    'totalSales': totalSales,
    'lines': {
      for (final e in lines.entries)
        if (e.value.isNotEmpty)
          e.key.name: [for (final l in e.value) l.toJson()],
    },
    if (count != null) 'count': count!.toJson(),
    'closedBy': closedBy,
    'note': note,
  };

  factory DayTally.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('day is not an object');
    final day = json['day'];
    if (day is! String || !isDayKey(day)) {
      throw const FormatException('day has no valid date');
    }
    int amount(String key) {
      final v = json[key] ?? 0;
      if (v is! int || v < 0 || v > maxAmount) {
        throw FormatException('$day: "$key" is not a valid amount');
      }
      return v;
    }

    final lines = <Section, List<Line>>{};
    final rawLines = json['lines'];
    if (rawLines is Map) {
      rawLines.forEach((k, v) {
        final s = Section.byName('$k');
        if (s == null) throw FormatException('$day: unknown section "$k"');
        if (v is! List) throw FormatException('$day: "$k" is not a list');
        lines[s] = [for (final l in v) Line.fromJson(l)];
      });
    }
    final closedBy = json['closedBy'];
    final note = json['note'];
    return DayTally(
      day: day,
      opening: amount('opening'),
      totalSales: amount('totalSales'),
      lines: lines,
      count: json['count'] == null ? null : DrawerCount.fromJson(json['count']),
      closedBy: closedBy is String ? closedBy : '',
      note: note is String ? note : '',
    );
  }
}

enum GapStatus { notCounted, balanced, short, over }

/// Everything worked out from a [DayTally]. Recomputed, never stored, so a
/// rule fix applies to every past day too.
class TallyResult {
  const TallyResult({
    required this.cashSales,
    required this.expected,
    required this.counted,
    required this.gap,
    required this.status,
    required this.problems,
  });

  /// Total sales less the digital and credit slices.
  final int cashSales;

  /// What should be in the drawer now.
  final int expected;

  /// What is in the drawer, or null if not yet counted.
  final int? counted;

  /// counted − expected; negative is a shortage. Null if not counted.
  final int? gap;

  final GapStatus status;

  /// Figures that cannot all be right. The tally still adds up, but a gap
  /// worked out from them means nothing until they are fixed.
  final List<String> problems;
}

/// Works out the day. [tolerance] is how far off the drawer may be and still
/// be called balanced (rounding, a coin given as change) — the shop decides.
TallyResult computeTally(DayTally t, Market market, {int tolerance = 0}) {
  final digital = t.totalOf(Section.digital);
  final credit = t.totalOf(Section.credit);
  final cashSales = t.totalSales - digital - credit;

  var expected = t.opening + cashSales;
  for (final s in Section.values) {
    if (!s.partOfSales) expected += s.sign * t.totalOf(s);
  }

  final problems = <String>[];
  if (cashSales < 0) {
    problems.add(
      '${market.digitalLabel} plus ${market.creditWord} '
      '(${formatAmount(digital + credit, market)}) is more than total sales '
      '(${formatAmount(t.totalSales, market)}). Check total sales.',
    );
  }
  if (expected < 0) {
    problems.add(
      'More cash went out than the drawer ever held '
      '(${formatAmount(expected, market)}). A payment out is missing from '
      'the money in, or was entered twice.',
    );
  }

  final counted = t.count?.total;
  final gap = counted == null ? null : counted - expected;
  final GapStatus status;
  if (gap == null) {
    status = GapStatus.notCounted;
  } else if (gap.abs() <= tolerance) {
    status = GapStatus.balanced;
  } else {
    status = gap < 0 ? GapStatus.short : GapStatus.over;
  }

  return TallyResult(
    cashSales: cashSales,
    expected: expected,
    counted: counted,
    gap: gap,
    status: status,
    problems: problems,
  );
}

/// `2026-12-08` for a date. Local calendar day; the time is ignored.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

bool isDayKey(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return false;
  final d = DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
  return dayKey(d) == s;
}

/// The calendar day after [day].
String nextDay(String day) {
  final p = day.split('-').map(int.parse).toList();
  return dayKey(DateTime(p[0], p[1], p[2] + 1));
}
