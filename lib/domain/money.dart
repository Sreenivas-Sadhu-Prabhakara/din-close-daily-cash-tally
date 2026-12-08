/// Money and markets.
///
/// Every amount in this app is a whole number of **minor units** in an `int`:
/// paise in India, centavos in the Philippines. Never a `double` — the whole
/// point of the tally is a gap that is exactly zero when the drawer is right,
/// and a binary fraction must not be able to invent a one-paisa shortage.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The two markets the app is written for. The market decides the currency
/// symbol, digit grouping, the words on screen and the notes and coins in
/// the drawer count.
enum Market {
  india(
    symbol: '₹',
    code: 'INR',
    digitalLabel: 'UPI',
    creditWord: 'udhaar',
    indianGrouping: true,
    // RBI notes and coins in everyday circulation. ₹20 and ₹10 exist as both
    // note and coin; the count only needs the value. The ₹2000 note was
    // withdrawn from circulation in 2023 — count any under "Other".
    denominations: [50000, 20000, 10000, 5000, 2000, 1000, 500, 200, 100],
  ),
  philippines(
    symbol: '₱',
    code: 'PHP',
    digitalLabel: 'GCash / Maya',
    creditWord: 'utang',
    indianGrouping: false,
    // BSP New Generation Currency bills and coins. ₱20 exists as both bill
    // and coin; the count only needs the value.
    denominations: [
      100000,
      50000,
      20000,
      10000,
      5000,
      2000,
      1000,
      500,
      100,
      25,
      5,
      1,
    ],
  );

  const Market({
    required this.symbol,
    required this.code,
    required this.digitalLabel,
    required this.creditWord,
    required this.indianGrouping,
    required this.denominations,
  });

  final String symbol;
  final String code;

  /// What a shop calls a payment straight to its phone.
  final String digitalLabel;

  /// The everyday word for goods given on credit.
  final String creditWord;

  /// `1,00,000` (lakh grouping) instead of `100,000`.
  final bool indianGrouping;

  /// Notes and coins, largest first, in minor units.
  final List<int> denominations;

  /// Paise per rupee and centavos per peso are both 100.
  int get minorPerMajor => 100;

  static Market byName(String? name) =>
      Market.values.firstWhere((m) => m.name == name, orElse: () => india);
}

/// The largest single amount accepted: one crore rupees or ten million pesos
/// (10,000,000.00). A day's takings in a small shop is nowhere near; anything
/// bigger is a slipped finger, and the cap keeps sums far from overflow.
const int maxAmount = 1000000000;

/// Reads a typed amount and returns minor units, or `null` if it is not one.
///
/// Accepts `250`, `1,250`, `1,00,000`, `1250.5`, `₹250`, `Rs. 250`,
/// `INR 250`, `₱250`, `P250`, `PHP 250`. More than two decimal places is
/// rejected rather than silently rounded, and so is a negative amount or
/// anything over [maxAmount]. An empty field reads as zero.
int? parseAmount(String raw) {
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return 0;
  for (final prefix in const ['₹', 'rs.', 'rs', 'inr', '₱', 'php', 'p']) {
    if (s.startsWith(prefix)) {
      s = s.substring(prefix.length).trim();
      break;
    }
  }
  s = s.replaceAll(',', '');
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final whole = int.parse(m.group(1)!);
  final frac = int.parse((m.group(2) ?? '0').padRight(2, '0'));
  final total = whole * 100 + frac;
  return total > maxAmount ? null : total;
}

/// Formats minor units for people: `₹1,00,000`, `₱1,250.50`, `-₹75`.
/// Paise and centavos are shown only when non-zero.
String formatAmount(int minor, Market market) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final whole = _group((abs ~/ 100).toString(), market.indianGrouping);
  final frac = abs % 100;
  final body = frac == 0 ? whole : '$whole.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}${market.symbol}$body';
}

/// Plain decimal for a field the user is about to edit: `250` or `250.50`.
String amountToInput(int minor) {
  final whole = minor ~/ 100;
  final frac = minor % 100;
  return frac == 0 ? '$whole' : '$whole.${frac.toString().padLeft(2, '0')}';
}

/// Plain decimal for a CSV cell, always two places: `250.00`, `-75.50`.
String amountToCsv(int minor) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Label for a note or coin: `₹500`, `₱1`, `25 sentimo`.
String denominationLabel(int minor, Market market) =>
    minor >= 100 ? formatAmount(minor, market) : '$minor sentimo';

String _group(String digits, bool indian) {
  if (digits.length <= 3) return digits;
  if (!indian) {
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }
  // Last three digits, then groups of two: 12,34,56,789.
  final head = digits.substring(0, digits.length - 3);
  final tail = digits.substring(digits.length - 3);
  final out = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) out.write(',');
    out.write(head[i]);
  }
  return '$out,$tail';
}
