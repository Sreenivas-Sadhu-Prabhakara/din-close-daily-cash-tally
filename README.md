# Din-Close — daily cash tally for kirana shops and sari-sari stores

At the end of the day most small shops cannot say whether the cash drawer is right. Sales were
part cash, part UPI or GCash, some goods went on credit, suppliers and small expenses were paid
from the drawer, and someone in the family took cash for home. Din-Close is a one-screen Flutter
app that turns all of that into the cash that **should** be in the drawer, lets you count what
**is** there note by note, and shows the **gap**. Offline, on-device, no account.

Explainer site: **https://sreenivas-sadhu-prabhakara.github.io/din-close-daily-cash-tally/** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/), open-source tools
for micro and small businesses in India and the Philippines.

## What it does

- **One-screen close**, in the order the figures come: opening cash, total sales, then the lines
  that explain the drawer — each a list of named entries with a running total:

  ```text
  cash sales    = total sales − paid by UPI/GCash/Maya − given on credit (udhaar/utang)
  expected cash = opening cash + cash sales
                + old credit collected in cash + other cash put in
                − cash purchases − cash expenses
                − owner's personal drawings − cash sent to bank/safe
  gap           = counted cash − expected cash        (negative = short)
  ```

- **Drawer count** by denomination (₹500 … ₹1, or ₱1000 … 1 sentimo) with subtotals, plus an
  "other cash" line for loose coins, a withdrawn ₹2000 note, or the whole drawer as one figure.
- **Live result** at the top: expected, counted, and *Balanced* / *Short by* / *Over by*. An
  uncounted drawer has no gap; a drawer counted at zero does.
- **Sanity checks**: UPI + credit larger than total sales, or more cash paid out than the drawer
  ever held, are flagged instead of silently producing a meaningless gap.
- **Allowed difference** (tolerance), set by the shop; default 0. The tolerance in force on the
  night is stored with each closed day, so changing it later does not re-colour history.
- **Close the day**: say how much cash stays for tomorrow (default: all of it). The rest is
  recorded as taken out after the count. Tomorrow's draft opens with that float. Closing the
  same date again replaces the earlier close.
- **Message for the owner** — a plain-text summary to copy into any chat app.
- **Closed days** with a 7-day and 30-day leakage view: days short, total short, worst day, days
  over, net, and the owner's personal drawings. **CSV export** (copy) of every closed day, with
  spreadsheet-formula defusing on free text.
- **India or Philippines** setting: ₹ with lakh grouping (`₹1,00,000`), UPI, udhaar; or ₱ with
  thousands grouping, GCash / Maya, utang, sentimo coins.

## Who it's for

Owners of kirana shops, general stores, sari-sari stores and other cash-heavy small retailers in
India and the Philippines — and the family member who "closes the shop" each night and needs to
tell the owner, in one message, whether the drawer is right.

## The named rules it relates to

The catalog entry for this tool says there is no material regulation. The app does not implement
a statutory calculation; it keeps records that make the following obligations easier to meet.

| Rule | How the app relates to it |
| --- | --- |
| Income-tax Act, 2025 (India), section 62 — maintenance of books of account, from 1 April 2026 (<https://egazette.gov.in/WriteReadData/2025/265620.pdf>, checked 22 Dec 2026). For years up to 31 March 2026: Income-tax Act, 1961, section 44AA | Each closed day is a dated cash record (opening, receipts by mode, cash payments, closing count) that can be exported as CSV for the books. It is not itself a set of books of account. |
| Central Goods and Services Tax Act, 2017 (India), section 35 — accounts and other records | Sales are entered as totals from the shop's own bill book; the app does not issue or store tax invoices. |
| National Internal Revenue Code (Philippines), section 232 — keeping of books of accounts | As for India: a daily cash record to support, not replace, the books the BIR requires. |
| Owner's drawings kept apart from business expenses (general accounting practice, no section number) | "Owner took for personal use" is a separate line, never netted into shop expenses, and is totalled over 7 and 30 days. |

Thresholds and rules change; check current rules with your accountant for anything tax-related.
No rate, threshold or form number is built into the app.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator
flutter run -d chrome       # or in a browser

flutter test                # domain rules + widget flows
flutter analyze

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
flutter build web           # a static build for a counter laptop
```

### How the code is laid out

```
lib/domain/   pure Dart, no Flutter imports (a test enforces it)
  money.dart       paise/centavos as int; parse/format ₹ and ₱; markets and denominations
  tally.dart       sections, lines, drawer count, the day's tally and computeTally()
  book.dart        closing a day, carry-forward, closed days, leakage summary, JSON
  export.dart      owner's message and CSV
lib/data/     shared_preferences repository (one JSON document) and the ChangeNotifier store
lib/ui/       the tally screen, closed days, settings
test/         money, tally, book, export, purity and widget tests
docs/         the explainer site served by GitHub Pages
```

The only package beyond Flutter is `shared_preferences`, to keep the book on the device.

## Scope and accuracy

- **Does not connect to UPI, GCash, Maya or any bank.** The digital figure is what you type; the
  app cannot tell you whether that money actually arrived. Check the payment app's history.
- **Not a credit ledger.** Credit given and collected are entered only to explain the drawer;
  per-customer balances are not kept. (Open MSME has a separate credit-ledger tool.)
- **Not accounting, GST or BIR software.** No invoices, no tax figures, no filing.
- **Total sales comes from you.** If the shop has no bill book or sales record, there is nothing
  independent to reconcile against, and the gap will only be as honest as that figure.
- **One phone or browser, no sync, no automatic backup.** Copy the CSV now and then. A browser
  build keeps its data in that browser's local storage.
- **A closed day is final.** To correct one, set the draft date to that day and close it again,
  which replaces it; or delete it from the closed-days list.
- **Changing country** clears tonight's drawer count and shows closed days in the new currency;
  it does not convert amounts. Pick it once.
- Denomination lists are the notes and coins in everyday circulation (RBI / BSP); anything else
  goes in "other cash counted".
- The catalog entry writes the sum as "opening + cash sales + UPI/GCash − …". The app does not
  add UPI/GCash money to the expected drawer — it is in the phone, not the drawer. It subtracts
  UPI/GCash and credit from total sales instead, so the result can be compared with a note count.

## License

MIT — see [LICENSE](LICENSE).
