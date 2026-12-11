import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../data/models/report_model.dart';
import '../data/services/api_service.dart';

/// Provider laporan harian/bulanan.
class ReportProvider extends ChangeNotifier {
  ReportProvider(this._api);

  final ApiService _api;

  ReportPeriodType _period = ReportPeriodType.daily;
  DateTime _selectedDate = DateTime.now();
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  ReportModel? _report;
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  ReportPeriodType get period => _period;
  DateTime get selectedDate => _selectedDate;
  DateTime get selectedMonth => _selectedMonth;
  ReportModel? get report => _report;
  bool get loading => _loading;
  String? get error => _error;

  String get periodLabel {
    if (_period == ReportPeriodType.daily) {
      return _formatDate(_selectedDate);
    }
    return DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth);
  }

  Future<void> loadDaily(DateTime date) async {
    _period = ReportPeriodType.daily;
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
    await _fetch();
  }

  Future<void> loadMonthly(DateTime month) async {
    _period = ReportPeriodType.monthly;
    _selectedMonth = DateTime(month.year, month.month);
    notifyListeners();
    await _fetch();
  }

  Future<void> setPeriod(ReportPeriodType period) async {
    if (_period == period) {
      return;
    }
    _period = period;
    notifyListeners();
    await _fetch();
  }

  Future<void> selectDate(DateTime date) async {
    _selectedDate = DateTime(date.year, date.month, date.day);
    _period = ReportPeriodType.daily;
    notifyListeners();
    await _fetch();
  }

  Future<void> selectMonth(DateTime month) async {
    _selectedMonth = DateTime(month.year, month.month);
    _period = ReportPeriodType.monthly;
    notifyListeners();
    await _fetch();
  }

  Future<void> refresh() => _fetch();

  Future<void> _fetch() async {
    final int requestId = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final ReportModel result = await _api.fetchReportSummary(
        period: _period,
        date: _selectedDate,
        month: _selectedMonth,
      );
      if (requestId != _requestId) {
        return;
      }
      _report = result;
    } on ApiException catch (e) {
      if (requestId != _requestId) {
        return;
      }
      _error = e.message;
    } catch (_) {
      if (requestId != _requestId) {
        return;
      }
      _error = 'Gagal memuat laporan.';
    } finally {
      if (requestId == _requestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  String _formatDate(DateTime date) {
    return DateFormat('d MMMM yyyy', 'id_ID').format(date);
  }
}
