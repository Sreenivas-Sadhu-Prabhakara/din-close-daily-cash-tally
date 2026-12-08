import 'package:din_close/data/book_repository.dart';
import 'package:din_close/data/tally_store.dart';
import 'package:din_close/domain/tally.dart';
import 'package:din_close/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real widget tree with a fixed clock.
Future<TallyStore> pumpApp(WidgetTester tester, {BookRepository? repo}) async {
  tester.view.physicalSize = const Size(420, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = TallyStore(
    repo ?? BookRepository.unavailable(),
    clock: () => DateTime(2026, 12, 8, 21),
  );
  await tester.pumpWidget(DinCloseApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Finder field(String label) => find.widgetWithText(TextField, label);

void main() {
  testWidgets('one evening: enter, count, see the gap, close', (tester) async {
    final store = await pumpApp(tester);
    expect(find.textContaining('no storage'), findsOneWidget);
    expect(find.text('Count the drawer to see the gap'), findsOneWidget);
    expect(find.text('2026-12-08'), findsOneWidget);

    await tester.enterText(field('Opening cash in drawer'), '2,000');
    await tester.pump();
    await tester.enterText(field('Total sales today'), '5000');
    await tester.pump();

    // Add a UPI payment through the dialog.
    await tester.tap(find.text('Add payment'));
    await tester.pumpAndSettle();
    await tester.enterText(field('What for'), 'QR');
    await tester.enterText(field('Amount'), '1500');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(store.draft.totalOf(Section.digital), 150000);

    // Expenses: ₹200 tea.
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    await tester.enterText(field('What for'), 'Tea');
    await tester.enterText(field('Amount'), '200');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    // Expected 2000 + (5000 − 1500) − 200 = 5,300.
    expect(store.book.draftResult.expected, 530000);
    expect(find.text('₹5,300'), findsWidgets);

    // A bad amount is refused and said so.
    await tester.enterText(field('Other cash counted'), '12.345');
    await tester.pump();
    expect(find.text('Not an amount'), findsOneWidget);
    expect(store.draft.count, isNull);

    // Count: 10 × ₹500 + ₹250 loose = ₹5,250 → short ₹50.
    await tester.enterText(find.widgetWithText(TextField, 'pcs').first, '10');
    await tester.enterText(field('Other cash counted'), '250');
    await tester.pumpAndSettle();
    expect(find.text('Short by ₹50'), findsOneWidget);

    await tester.enterText(field('Closed by'), 'Anita');
    await tester.tap(find.text('Close the day'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Left for tomorrow'), '2000');
    await tester.tap(find.widgetWithText(FilledButton, 'Close day'));
    await tester.pumpAndSettle();
    expect(find.text('2026-12-08 closed'), findsOneWidget);
    expect(find.textContaining('SHORT by ₹50'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Tomorrow opens with the ₹2,000 left, and the form is fresh.
    expect(store.draft.day, '2026-12-09');
    expect(store.draft.opening, 200000);
    expect(find.text('Count the drawer to see the gap'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(field('Opening cash in drawer'))
          .controller!
          .text,
      '2000',
    );

    // History shows the closed day and the shortage.
    await tester.tap(find.byTooltip('Closed days'));
    await tester.pumpAndSettle();
    expect(find.text('Short ₹50'), findsOneWidget);
    expect(find.text('Last 7 days · 1 closed'), findsOneWidget);
    await tester.tap(find.text('2026-12-08'));
    await tester.pumpAndSettle();
    expect(find.text('Taken out after count'), findsOneWidget);
    expect(find.text('₹3,250'), findsOneWidget);
  });

  testWidgets('closing without a count is refused', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('Close the day'));
    await tester.pumpAndSettle();
    expect(find.text('Count the drawer before closing.'), findsOneWidget);
    expect(store.book.closed, isEmpty);
  });

  testWidgets('Philippines: pesos, GCash and sentimo coins', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Philippines ₱'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('− Paid by GCash / Maya'), findsOneWidget);
    expect(find.text('25 sentimo'), findsOneWidget);
    expect(find.text('₱1,000'), findsOneWidget);
    expect(store.market.name, 'philippines');
  });

  testWidgets('the book survives a restart', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = await pumpApp(tester, repo: BookRepository(prefs));
    await store.setOpening(150000);
    await store.setOtherCash(150000);
    expect(await store.closeDay(), isNull);

    final again = TallyStore(BookRepository(prefs));
    expect(again.book.closed.single.day, '2026-12-08');
    expect(again.draft.opening, 150000);
    expect(again.loadError, isNull);
  });

  testWidgets('an unreadable book is kept aside, not overwritten', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      BookRepository.storageKey: '{"draft": 5}',
    });
    final prefs = await SharedPreferences.getInstance();
    await pumpApp(tester, repo: BookRepository(prefs));
    expect(find.textContaining('could not be read'), findsOneWidget);
    expect(
      prefs.getString('${BookRepository.storageKey}.unreadable'),
      '{"draft": 5}',
    );
  });
}
