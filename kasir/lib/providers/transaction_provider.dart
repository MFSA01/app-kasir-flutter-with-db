import 'package:flutter/foundation.dart';

import '../data/models/transaction_model.dart';
import '../data/services/api_service.dart';

/// Provider daftar riwayat transaksi dengan filter server-side.
class TransactionProvider extends ChangeNotifier {
  TransactionProvider(this._api);

  final ApiService _api;

  List<TransactionModel> _transactions = <TransactionModel>[];
  DateTime? _startDate;
  DateTime? _endDate;
  String _paymentMethod = '';
  String _search = '';
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  List<TransactionModel> get transactions => _transactions;
  DateTime? get startDate => _startDate;
  DateTime? get endDate => _endDate;
  String get paymentMethod => _paymentMethod;
  String get search => _search;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasFilter =>
      _startDate != null ||
      _endDate != null ||
      _paymentMethod.isNotEmpty ||
      _search.trim().isNotEmpty;

  Future<void> refresh() async {
    final int requestId = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final List<TransactionModel> result = await _api.fetchTransactions(
        startDate: _startDate,
        endDate: _endDate,
        paymentMethod: _paymentMethod.isEmpty ? null : _paymentMethod,
        search: _search,
        limit: 200,
      );
      if (requestId != _requestId) {
        return;
      }
      _transactions = result;
    } on ApiException catch (e) {
      if (requestId != _requestId) {
        return;
      }
      _error = e.message;
    } catch (_) {
      if (requestId != _requestId) {
        return;
      }
      _error = 'Gagal memuat riwayat transaksi.';
    } finally {
      if (requestId == _requestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setDateRange(DateTime? start, DateTime? end) async {
    _startDate = start == null
        ? null
        : DateTime(start.year, start.month, start.day);
    _endDate = end == null ? null : DateTime(end.year, end.month, end.day);
    await refresh();
  }

  Future<void> setPaymentMethod(String method) async {
    _paymentMethod = method;
    await refresh();
  }

  Future<void> setSearch(String value) async {
    _search = value.trim();
    await refresh();
  }

  Future<void> clearFilters() async {
    _startDate = null;
    _endDate = null;
    _paymentMethod = '';
    _search = '';
    await refresh();
  }

  Future<TransactionModel> fetchDetail(int id) {
    return _api.fetchTransaction(id);
  }
}
