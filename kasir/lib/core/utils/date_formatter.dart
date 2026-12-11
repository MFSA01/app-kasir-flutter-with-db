import 'package:intl/intl.dart';

/// Format tanggal & waktu lokal Indonesia.
class AppDateFormatter {
  AppDateFormatter._();

  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

  static String dateTime(DateTime value) => _dateTime.format(value);

  /// Format nilai `created_at` dari API (`YYYY-MM-DD HH:mm:ss`).
  static String fromApi(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '-';
    }
    final DateTime? parsed = DateTime.tryParse(
      value.trim().replaceFirst(' ', 'T'),
    );
    if (parsed == null) {
      return value;
    }
    return _dateTime.format(parsed);
  }
}
