import 'package:din_close/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseAmount', () {
    test('plain, grouped, decimal and with currency marks', () {
      expect(parseAmount('250'), 25000);
      expect(parseAmount('1,250'), 125000);
      expect(parseAmount('1,00,000'), 10000000);
      expect(parseAmount('1250.5'), 125050);
      expect(parseAmount('1250.05'), 125005);
      expect(parseAmount('₹250'), 25000);
      expect(parseAmount('Rs. 250'), 25000);
      expect(parseAmount('rs250'), 25000);
      expect(parseAmount('INR 250'), 25000);
      expect(parseAmount('₱250'), 25000);
      expect(parseAmount('P250'), 25000);
      expect(parseAmount('PHP 250.75'), 25075);
      expect(parseAmount('  '), 0);
      expect(parseAmount('0'), 0);
    });

    test('rejects what is not an amount', () {
      expect(parseAmount('-5'), isNull);
      expect(parseAmount('1.234'), isNull);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount('1.2.3'), isNull);
      expect(parseAmount('10000001'), isNull); // over the cap
      expect(parseAmount('10000000'), maxAmount);
    });
  });

  group('formatAmount', () {
    test('India uses lakh grouping', () {
      const m = Market.india;
      expect(formatAmount(0, m), '₹0');
      expect(formatAmount(99900, m), '₹999');
      expect(formatAmount(100000, m), '₹1,000');
      expect(formatAmount(10000000, m), '₹1,00,000');
      expect(formatAmount(123456789, m), '₹12,34,567.89');
      expect(formatAmount(-5000, m), '-₹50');
    });

    test('Philippines uses thousands grouping', () {
      const m = Market.philippines;
      expect(formatAmount(10000000, m), '₱100,000');
      expect(formatAmount(123456789, m), '₱1,234,567.89');
      expect(formatAmount(25, m), '₱0.25');
    });

    test('round-trips through the edit field', () {
      for (final v in [0, 5, 100, 12345, 10000000]) {
        expect(parseAmount(amountToInput(v)), v);
      }
    });
  });

  test('CSV amounts always carry two places', () {
    expect(amountToCsv(25000), '250.00');
    expect(amountToCsv(-5050), '-50.50');
    expect(amountToCsv(5), '0.05');
  });

  test('denomination lists are largest first and distinct', () {
    for (final m in Market.values) {
      final d = m.denominations;
      expect(d.toSet().length, d.length);
      for (var i = 1; i < d.length; i++) {
        expect(d[i] < d[i - 1], isTrue, reason: '${m.name} $d');
      }
    }
    expect(denominationLabel(50000, Market.india), '₹500');
    expect(denominationLabel(25, Market.philippines), '25 sentimo');
  });

  test('unknown stored market falls back to India', () {
    expect(Market.byName('philippines'), Market.philippines);
    expect(Market.byName('mars'), Market.india);
    expect(Market.byName(null), Market.india);
  });
}
