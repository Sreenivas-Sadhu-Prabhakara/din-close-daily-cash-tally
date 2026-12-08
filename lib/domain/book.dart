/// The book: settings, tonight's draft, and every closed day.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';
import 'tally.dart';

/// A day that has been closed. Its figures are final; its result is
/// recomputed from them with the tolerance that applied on the night.
class ClosedDay {
  const ClosedDay({
    required this.tally,
    required this.carryForward,
    required this.tolerance,
  });

  final DayTally tally;

  /// Cash left in the drawer for tomorrow's opening. The rest of the counted
  /// cash was taken out after the count (to the safe, the bank, the owner).
  final int carryForward;

  /// The shop's tolerance on the night it was closed.
  final int tolerance;

  String get day => tally.day;

  TallyResult result(Market m) => computeTally(tally, m, tolerance: tolerance);

  /// Counted cash that left the drawer after closing.
  int get takenOutAfterClose => (tally.count?.total ?? 0) - carryForward;

  Map<String, Object?> toJson() => {
    'tally': tally.toJson(),
    'carryForward': carryForward,
    'tolerance': tolerance,
  };

  factory ClosedDay.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('closed day is not an object');
    }
    final tally = DayTally.fromJson(json['tally']);
    if (tally.count == null) {
      throw FormatException('${tally.day}: closed without a count');
    }
    final carry = json['carryForward'];
    final tol = json['tolerance'] ?? 0;
    if (carry is! int || carry < 0 || carry > tally.count!.total) {
      throw FormatException('${tally.day}: bad carry-forward');
    }
    if (tol is! int || tol < 0) {
      throw FormatException('${tally.day}: bad tolerance');
    }
    return ClosedDay(tally: tally, carryForward: carry, tolerance: tol);
  }
}

class Book {
  const Book({
    required this.market,
    required this.tolerance,
    required this.draft,
    this.closed = const [],
  });

  factory Book.start(String today) => Book(
    market: Market.india,
    tolerance: 0,
    draft: DayTally(day: today),
  );

  final Market market;

  /// How far off the drawer may be and still count as balanced. Default 0:
  /// the owner decides whether small change is worth chasing.
  final int tolerance;

  /// Tonight's tally, saved as it is typed.
  final DayTally draft;

  /// Closed days, newest first, at most one per date.
  final List<ClosedDay> closed;

  TallyResult get draftResult =>
      computeTally(draft, market, tolerance: tolerance);

  ClosedDay? closedOn(String day) {
    for (final c in closed) {
      if (c.day == day) return c;
    }
    return null;
  }

  Book copyWith({
    Market? market,
    int? tolerance,
    DayTally? draft,
    List<ClosedDay>? closed,
  }) => Book(
    market: market ?? this.market,
    tolerance: tolerance ?? this.tolerance,
    draft: draft ?? this.draft,
    closed: closed ?? this.closed,
  );

  /// Switching market changes the notes in the drawer, so tonight's count is
  /// cleared. Closed days keep their figures.
  Book withMarket(Market m) => m == market
      ? this
      : copyWith(market: m, draft: draft.copyWith(clearCount: true));

  /// Closes tonight's draft. Returns the next book, or an error sentence.
  ///
  /// [carryForward] is the cash left in the drawer for tomorrow; null means
  /// all of the counted cash stays. The next draft opens with it, on the
  /// later of [today] and the day after the one just closed. A day closed a
  /// second time replaces the first close.
  (Book?, String?) close({required String today, int? carryForward}) {
    final count = draft.count;
    if (count == null) return (null, 'Count the drawer before closing.');
    final carry = carryForward ?? count.total;
    if (carry < 0 || carry > count.total) {
      return (
        null,
        'Cash left for tomorrow must be between ${formatAmount(0, market)} '
            'and the ${formatAmount(count.total, market)} counted.',
      );
    }
    final done = ClosedDay(
      tally: draft,
      carryForward: carry,
      tolerance: tolerance,
    );
    final rest = [
      for (final c in closed)
        if (c.day != draft.day) c,
    ];
    final all = [done, ...rest]..sort((a, b) => b.day.compareTo(a.day));
    final after = nextDay(draft.day);
    final nextDraft = DayTally(
      day: today.compareTo(after) > 0 ? today : after,
      opening: carry,
      closedBy: draft.closedBy,
    );
    return (copyWith(closed: all, draft: nextDraft), null);
  }

  Book withoutClosed(String day) => copyWith(
    closed: [
      for (final c in closed)
        if (c.day != day) c,
    ],
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    'market': market.name,
    'tolerance': tolerance,
    'draft': draft.toJson(),
    'closed': [for (final c in closed) c.toJson()],
  };

  factory Book.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('book is not an object');
    final tol = json['tolerance'] ?? 0;
    if (tol is! int || tol < 0 || tol > maxAmount) {
      throw const FormatException('bad tolerance');
    }
    final rawClosed = json['closed'] ?? const [];
    if (rawClosed is! List) throw const FormatException('closed is not a list');
    final closed = [for (final c in rawClosed) ClosedDay.fromJson(c)]
      ..sort((a, b) => b.day.compareTo(a.day));
    return Book(
      market: Market.byName(json['market'] as String?),
      tolerance: tol,
      draft: DayTally.fromJson(json['draft']),
      closed: closed,
    );
  }
}

/// How the drawer has gone over a stretch of closed days.
class LeakageSummary {
  const LeakageSummary({
    required this.days,
    required this.shortDays,
    required this.overDays,
    required this.totalShort,
    required this.totalOver,
    required this.largestShort,
    required this.drawings,
  });

  final int days;
  final int shortDays;
  final int overDays;

  /// Sum of shortages, as a positive number.
  final int totalShort;

  /// Sum of excesses.
  final int totalOver;

  /// The worst single shortage, positive; 0 if none.
  final int largestShort;

  /// Personal cash taken from the shop in the stretch.
  final int drawings;

  /// totalOver − totalShort: negative means the drawer is leaking.
  int get net => totalOver - totalShort;
}

/// Sums closed days with `from <= day <= to` (both `yyyy-mm-dd`).
LeakageSummary summarize(
  List<ClosedDay> closed,
  Market market, {
  required String from,
  required String to,
}) {
  var days = 0, shortDays = 0, overDays = 0;
  var totalShort = 0, totalOver = 0, largest = 0, drawings = 0;
  for (final c in closed) {
    if (c.day.compareTo(from) < 0 || c.day.compareTo(to) > 0) continue;
    days++;
    drawings += c.tally.totalOf(Section.drawings);
    final r = c.result(market);
    final gap = r.gap ?? 0;
    if (r.status == GapStatus.short) {
      shortDays++;
      totalShort += -gap;
      if (-gap > largest) largest = -gap;
    } else if (r.status == GapStatus.over) {
      overDays++;
      totalOver += gap;
    }
  }
  return LeakageSummary(
    days: days,
    shortDays: shortDays,
    overDays: overDays,
    totalShort: totalShort,
    totalOver: totalOver,
    largestShort: largest,
    drawings: drawings,
  );
}

/// The first day of the [n]-day window that ends on [day].
String windowStart(String day, int n) {
  final p = day.split('-').map(int.parse).toList();
  return dayKey(DateTime(p[0], p[1], p[2] - (n - 1)));
}
