import 'package:flutter_test/flutter_test.dart';
import 'package:kasir/core/utils/currency_formatter.dart';

void main() {
  test('CurrencyFormatter memformat Rupiah dengan pemisah ribuan', () {
    expect(CurrencyFormatter.format(15000), 'Rp 15.000');
    expect(CurrencyFormatter.format(0), 'Rp 0');
  });

  test('CurrencyFormatter.parse mengambil digit dari input teks', () {
    expect(CurrencyFormatter.parse('Rp 15.000'), 15000);
    expect(CurrencyFormatter.parse(''), 0);
  });
}
