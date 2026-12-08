import 'package:din_close/domain/money.dart';
import 'package:din_close/domain/tally.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  const m = Market.india;

  test('worked example: expected ₹6,720, counted ₹6,670, short ₹50', () {
    final r = computeTally(kiranaEvening(), m);
    expect(r.cashSales, 790000); // 18,450 − 9,200 − 1,350
    expect(r.expected, 672000); // 2,000 + 7,900 + 600 − 3,000 − 280 − 500
    expect(r.counted, 667000);
    expect(r.gap, -5000);
    expect(r.status, GapStatus.short);
    expect(r.problems, isEmpty);
  });

  test('every section moves the expected drawer the right way', () {
    const base = DayTally(day: '2026-12-08', opening: 100000, totalSales: 0);
    expect(computeTally(base, m).expected, 100000);
    for (final s in Section.values) {
      final t = base.withLine(s, const Line('x', 1000));
      final want = s.partOfSales ? 100000 - 1000 : 100000 + s.sign * 1000;
      expect(computeTally(t, m).expected, want, reason: s.name);
    }
    // cash in and collections add; everything else takes away.
    expect(Section.collections.sign, 1);
    expect(Section.cashIn.sign, 1);
  });

  test('tolerance decides balanced, short and over', () {
    final t = kiranaEvening(); // gap −50
    expect(computeTally(t, m, tolerance: 5000).status, GapStatus.balanced);
    expect(computeTally(t, m, tolerance: 4999).status, GapStatus.short);
    final over = t.copyWith(
      count: t.count!.withOther(10000), // +₹100 → gap +₹50
    );
    expect(computeTally(over, m).gap, 5000);
    expect(computeTally(over, m).status, GapStatus.over);
    final exact = t.copyWith(count: t.count!.withOther(5000));
    expect(computeTally(exact, m).gap, 0);
    expect(computeTally(exact, m).status, GapStatus.balanced);
  });

  test('an uncounted drawer has no gap; an empty counted drawer does', () {
    final t = kiranaEvening().copyWith(clearCount: true);
    final r = computeTally(t, m);
    expect(r.counted, isNull);
    expect(r.gap, isNull);
    expect(r.status, GapStatus.notCounted);

    final empty = t.copyWith(count: const DrawerCount());
    final e = computeTally(empty, m);
    expect(e.counted, 0);
    expect(e.gap, -672000);
    expect(e.status, GapStatus.short);
  });

  test('flags digital + credit above total sales', () {
    final t = kiranaEvening().copyWith(totalSales: 1000000);
    final r = computeTally(t, m);
    expect(r.cashSales, 1000000 - 1055000);
    expect(r.problems.first, contains('more than total sales'));
  });

  test('flags a drawer that would have gone below zero', () {
    const t = DayTally(
      day: '2026-12-08',
      lines: {
        Section.expenses: [Line('Rent', 500000)],
      },
    );
    final r = computeTally(t, m);
    expect(r.expected, -500000);
    expect(r.problems.single, contains('More cash went out'));
  });

  test('drawer count adds notes, coins and other cash', () {
    var c = const DrawerCount();
    expect(c.total, 0);
    c = c.withPieces(50000, 3).withPieces(100, 7).withOther(1250);
    expect(c.total, 150000 + 700 + 1250);
    c = c.withPieces(50000, 0);
    expect(c.pieces.containsKey(50000), isFalse);
    expect(c.total, 700 + 1250);
  });

  test('lines can be added and removed', () {
    var t = const DayTally(day: '2026-12-08');
    t = t
        .withLine(Section.expenses, const Line('Tea', 800))
        .withLine(Section.expenses, const Line('Auto', 2000));
    expect(t.totalOf(Section.expenses), 2800);
    t = t.withoutLine(Section.expenses, 0);
    expect(t.linesOf(Section.expenses).single.label, 'Auto');
  });

  test('JSON round-trip keeps every figure', () {
    final t = kiranaEvening().copyWith(note: 'Gave ₹50 change twice?');
    final back = DayTally.fromJson(t.toJson());
    expect(back.toJson(), t.toJson());
    expect(computeTally(back, m).gap, computeTally(t, m).gap);
  });

  test('JSON reader refuses bad data', () {
    Map<String, Object?> j() => kiranaEvening().toJson();
    expect(
      () => DayTally.fromJson({...j(), 'day': '2026-02-30'}),
      throwsFormatException,
    );
    expect(
      () => DayTally.fromJson({...j(), 'opening': -1}),
      throwsFormatException,
    );
    expect(
      () => DayTally.fromJson({...j(), 'opening': 1.5}),
      throwsFormatException,
    );
    expect(
      () => DayTally.fromJson({
        ...j(),
        'lines': {'bribes': []},
      }),
      throwsFormatException,
    );
    expect(
      () => DayTally.fromJson({
        ...j(),
        'count': {
          'pieces': {'500': -2},
          'other': 0,
        },
      }),
      throwsFormatException,
    );
    expect(() => DayTally.fromJson('nope'), throwsFormatException);
  });

  test('day keys', () {
    expect(dayKey(DateTime(2026, 1, 5, 23, 59)), '2026-01-05');
    expect(isDayKey('2026-12-08'), isTrue);
    expect(isDayKey('2026-13-01'), isFalse);
    expect(isDayKey('2026-1-1'), isFalse);
    expect(nextDay('2026-12-31'), '2027-01-01');
    expect(nextDay('2028-02-28'), '2028-02-29');
  });
}
