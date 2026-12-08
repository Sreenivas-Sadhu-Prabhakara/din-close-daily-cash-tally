import 'package:din_close/domain/book.dart';
import 'package:din_close/domain/export.dart';
import 'package:din_close/domain/money.dart';
import 'package:din_close/domain/tally.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  ClosedDay closedExample({String note = ''}) => ClosedDay(
    tally: kiranaEvening().copyWith(note: note),
    carryForward: 200000,
    tolerance: 0,
  );

  test('closing message says what the owner needs to know', () {
    final msg = closingMessage(closedExample(note: 'Check UPI'), Market.india);
    expect(msg, startsWith('Din-Close 2026-12-08 — Anita'));
    expect(msg, contains('Total sales: ₹18,450'));
    expect(msg, contains('− Paid by UPI: ₹9,200'));
    expect(msg, contains('− Given on credit (udhaar): ₹1,350'));
    expect(msg, contains('+ Old udhaar collected in cash: ₹600'));
    expect(msg, contains('− Owner took for personal use: ₹500'));
    expect(msg, isNot(contains('Other cash put in'))); // zero lines left out
    expect(msg, contains('Expected in drawer: ₹6,720'));
    expect(msg, contains('Counted: ₹6,670'));
    expect(msg, contains('SHORT by ₹50'));
    expect(msg, contains('Taken out after count: ₹4,670'));
    expect(msg, contains('Left for tomorrow: ₹2,000'));
    expect(msg, endsWith('Note: Check UPI'));
  });

  test('closing message in pesos uses GCash / Maya and utang', () {
    final msg = closingMessage(closedExample(), Market.philippines);
    expect(msg, contains('Paid by GCash / Maya: ₱9,200'));
    expect(msg, contains('(utang)'));
  });

  test('CSV: header, oldest first, plain decimals', () {
    final a = closedExample();
    final b = ClosedDay(
      tally: kiranaEvening(day: '2026-12-09'),
      carryForward: 0,
      tolerance: 5000,
    );
    final csv = closedDaysCsv([b, a], Market.india).split('\n');
    expect(csv.first, csvHeader.join(','));
    expect(csv, hasLength(3));
    expect(
      csv[1],
      '2026-12-08,Anita,INR,2000.00,18450.00,9200.00,1350.00,7900.00,'
      '600.00,0.00,3000.00,280.00,500.00,0.00,6720.00,6670.00,-50.00,'
      'Short,2000.00,',
    );
    expect(csv[2], contains(',Balanced,0.00,'));
  });

  test('CSV quotes commas and defuses formulas in free text', () {
    final c = ClosedDay(
      tally: kiranaEvening().copyWith(
        note: '=HYPERLINK("x")',
        closedBy: 'Ravi, son',
      ),
      carryForward: 0,
      tolerance: 0,
    );
    final row = closedDaysCsv([c], Market.india).split('\n')[1];
    expect(row, contains('"Ravi, son"'));
    expect(row, endsWith('"\'=HYPERLINK(""x"")"'));
  });

  test('every section has a title in both markets', () {
    for (final m in Market.values) {
      for (final s in Section.values) {
        expect(sectionTitle(s, m), isNotEmpty);
      }
    }
    expect(statusWord(GapStatus.over), 'Over');
  });
}
