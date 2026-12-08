import 'package:din_close/domain/tally.dart';

/// The worked example used in the README and on the explainer page.
/// Amounts in paise.
DayTally kiranaEvening({String day = '2026-12-08'}) => DayTally(
  day: day,
  opening: 200000,
  totalSales: 1845000,
  lines: const {
    Section.digital: [Line('UPI QR', 600000), Line('UPI phone', 320000)],
    Section.credit: [Line('Ramesh', 85000), Line('Lakshmi', 50000)],
    Section.collections: [Line('Suresh', 60000)],
    Section.purchases: [Line('Milk supplier', 300000)],
    Section.expenses: [Line('Tea', 8000), Line('Auto', 20000)],
    Section.drawings: [Line('Home groceries', 50000)],
  },
  count: const DrawerCount(
    pieces: {50000: 8, 20000: 5, 10000: 12, 5000: 6, 2000: 7, 1000: 3},
  ),
  closedBy: 'Anita',
);
