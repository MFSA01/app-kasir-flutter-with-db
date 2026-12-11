import 'package:intl/intl.dart';

/// Formatter mata uang Rupiah. Contoh: Rp 15.000
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  /// Format angka menjadi "Rp 15.000".
  static String format(num value) => _rupiah.format(value);

  /// Ambil nilai integer dari input teks (abaikan titik, spasi, dan karakter non-digit).
  static int parse(String text) {
    final String digitsOnly = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return 0;
    }
    return int.tryParse(digitsOnly) ?? 0;
  }
}
