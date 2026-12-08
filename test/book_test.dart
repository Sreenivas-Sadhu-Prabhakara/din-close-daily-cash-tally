import 'package:din_close/domain/book.dart';
import 'package:din_close/domain/money.dart';
import 'package:din_close/domain/tally.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  Book withDraft(DayTally d) => Book.start(d.day).copyWith(draft: d);

  test('close needs a count', () {
    final b = withDraft(kiranaEvening().copyWith(clearCount: true));
    final (next, err) = b.close(today: '2026-12-08');
    expect(next, isNull);
    expect(err, contains('Count the drawer'));
  });

  test('close freezes the day and opens tomorrow with the cash left', () {
    final b = withDraft(kiranaEvening()).copyWith(tolerance: 100);
    final (next, err) = b.close(today: '2026-12-08', carryForward: 200000);
    expect(err, isNull);
    final c = next!.closed.single;
    expect(c.day, '2026-12-08');
    expect(c.carryForward, 200000);
    expect(c.tolerance, 100);
    expect(c.takenOutAfterClose, 667000 - 200000);
    expect(c.result(Market.india).gap, -5000);

    final d = next.draft;
    expect(d.day, '2026-12-09');
    expect(d.opening, 200000);
    expect(d.closedBy, 'Anita');
    expect(d.totalSales, 0);
    expect(d.count, isNull);
    expect(d.lines, isEmpty);
  });

  test('carry-forward defaults to all counted cash and is bounded', () {
    final b = withDraft(kiranaEvening());
    expect(b.close(today: '2026-12-08').$1!.draft.opening, 667000);
    expect(b.close(today: '2026-12-08', carryForward: 667001).$1, isNull);
    expect(b.close(today: '2026-12-08', carryForward: -1).$1, isNull);
    expect(b.close(today: '2026-12-08', carryForward: 0).$1, isNotNull);
  });

  test('closing a late day opens today, not the day after', () {
    final b = withDraft(kiranaEvening(day: '2026-12-01'));
    final (next, _) = b.close(today: '2026-12-08');
    expect(next!.draft.day, '2026-12-08');
  });

  test('closing the same date again replaces it; days stay newest first', () {
    var b = withDraft(kiranaEvening(day: '2026-12-06'));
    b = b.close(today: '2026-12-06').$1!;
    b = b.copyWith(draft: kiranaEvening(day: '2026-12-08'));
    b = b.close(today: '2026-12-08').$1!;
    b = b.copyWith(
      draft: kiranaEvening(day: '2026-12-06').copyWith(opening: 195000),
    );
    b = b.close(today: '2026-12-09').$1!;
    expect(b.closed.map((c) => c.day), ['2026-12-08', '2026-12-06']);
    expect(b.closedOn('2026-12-06')!.tally.opening, 195000);
    expect(
      b.closedOn('2026-12-06')!.result(Market.india).status,
      GapStatus.balanced,
    );
    b = b.withoutClosed('2026-12-08');
    expect(b.closed.map((c) => c.day), ['2026-12-06']);
  });

  test('tolerance used on the night stays with the closed day', () {
    var b = withDraft(kiranaEvening()).copyWith(tolerance: 5000);
    b = b.close(today: '2026-12-08').$1!.copyWith(tolerance: 0);
    expect(b.closed.single.result(Market.india).status, GapStatus.balanced);
    expect(b.draftResult.status, GapStatus.notCounted);
  });

  test('switching market clears only tonight\'s count', () {
    final b = withDraft(kiranaEvening());
    final ph = b.withMarket(Market.philippines);
    expect(ph.market, Market.philippines);
    expect(ph.draft.count, isNull);
    expect(ph.draft.totalSales, b.draft.totalSales);
    expect(identical(b.withMarket(Market.india), b), isTrue);
  });

  test('book JSON round-trip, and bad books are refused', () {
    var b = withDraft(kiranaEvening(day: '2026-12-07'));
    b = b.close(today: '2026-12-08', carryForward: 150000).$1!;
    b = b.withMarket(Market.philippines).copyWith(tolerance: 25);
    final back = Book.fromJson(b.toJson());
    expect(back.toJson(), b.toJson());

    final j = b.toJson();
    final closed = (j['closed']! as List).first as Map<String, Object?>;
    expect(
      () => Book.fromJson({
        ...j,
        'closed': [
          {...closed, 'carryForward': 99999999},
        ],
      }),
      throwsFormatException,
    );
    expect(() => Book.fromJson({...j, 'tolerance': -1}), throwsFormatException);
    expect(() => Book.fromJson([]), throwsFormatException);
  });

  test('leakage summary over a window', () {
    var b = Book.start('2026-12-01');
    // Dec 1 short 50, Dec 2 over 30, Dec 3 balanced, Dec 4 short 200.
    final extras = {
      '2026-12-01': 0,
      '2026-12-02': 8000,
      '2026-12-03': 5000,
      '2026-12-04': -15000,
    };
    extras.forEach((day, extra) {
      var d = kiranaEvening(day: day);
      if (extra < 0) {
        d = d.copyWith(count: d.count!.withPieces(5000, 6 + extra ~/ 5000));
      } else {
        d = d.copyWith(count: d.count!.withOther(extra));
      }
      b = b.copyWith(draft: d).close(today: day).$1!;
    });
    final all = summarize(
      b.closed,
      Market.india,
      from: '2026-12-01',
      to: '2026-12-04',
    );
    expect(all.days, 4);
    expect(all.shortDays, 2);
    expect(all.totalShort, 5000 + 20000);
    expect(all.largestShort, 20000);
    expect(all.overDays, 1);
    expect(all.totalOver, 3000);
    expect(all.net, 3000 - 25000);
    expect(all.drawings, 4 * 50000);

    final last2 = summarize(
      b.closed,
      Market.india,
      from: windowStart('2026-12-04', 2),
      to: '2026-12-04',
    );
    expect(last2.days, 2);
    expect(last2.shortDays, 1);
    expect(last2.totalShort, 20000);
  });

  test('window start', () {
    expect(windowStart('2026-12-08', 7), '2026-12-02');
    expect(windowStart('2026-03-01', 1), '2026-03-01');
    expect(windowStart('2026-03-01', 2), '2026-02-28');
  });
}
