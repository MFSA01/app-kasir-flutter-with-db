import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_endpoints.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/report_model.dart';
import '../models/store_settings_model.dart';
import '../models/transaction_model.dart';

/// Error dari pemanggilan REST API.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode = 0, this.data});

  final String message;
  final int statusCode;
  final dynamic data;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Service komunikasi ke backend Laragon.
///
/// Base URL dan token disimpan di [SharedPreferences] agar bertahan
/// antar sesi dan dapat diubah dari layar Login/Pengaturan.
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static const String _androidEmulatorBaseUrl =
      'http://10.0.2.2/kasir-toko-api';
  static const String _desktopBaseUrl = 'http://localhost/kasir-toko-api';

  /// Android emulator memakai 10.0.2.2; Windows/Chrome memakai localhost.
  static String get defaultBaseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return _androidEmulatorBaseUrl;
    }
    return _desktopBaseUrl;
  }

  static const String _baseUrlKey = 'api_base_url';
  static const String _tokenKey = 'api_token';
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;

  String _baseUrl = defaultBaseUrl;
  String? _token;

  String get baseUrl => _baseUrl;
  String? get token => _token;

  /// Muat base URL dan token tersimpan.
  Future<void> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? savedBaseUrl = prefs.getString(_baseUrlKey);
    if (savedBaseUrl != null && savedBaseUrl.trim().isNotEmpty) {
      _baseUrl = normalizeBaseUrl(savedBaseUrl);
    }

    final String? savedToken = prefs.getString(_tokenKey);
    _token = (savedToken == null || savedToken.isEmpty) ? null : savedToken;
  }

  /// Normalisasi base URL: tambah skema, buang spasi dan slash di akhir.
  static String normalizeBaseUrl(String value) {
    String url = value.trim();
    if (url.isEmpty) {
      return defaultBaseUrl;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// Simpan base URL baru dan kembalikan nilai yang sudah dinormalisasi.
  Future<String> saveBaseUrl(String value) async {
    final String normalized = normalizeBaseUrl(value);
    _baseUrl = normalized;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
    return normalized;
  }

  /// Simpan/hapus token login.
  Future<void> saveToken(String? token) async {
    _token = (token == null || token.isEmpty) ? null : token;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (_token == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, _token!);
    }
  }

  Map<String, String> get _headers {
    return <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
  }

  Uri _buildUri(String path, [Map<String, String>? query]) {
    final Uri uri = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) {
      return uri;
    }
    return uri.replace(
      queryParameters: <String, String>{...uri.queryParameters, ...query},
    );
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) {
    return _request('GET', path, query: query);
  }

  Future<dynamic> post(String path, {Object? body}) {
    return _request('POST', path, body: body);
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final Uri uri = _buildUri(path, query);
    http.Response response;

    try {
      if (method == 'POST') {
        response = await _client
            .post(
              uri,
              headers: _headers,
              body: jsonEncode(body ?? <String, dynamic>{}),
            )
            .timeout(_timeout);
      } else {
        response = await _client.get(uri, headers: _headers).timeout(_timeout);
      }
    } on TimeoutException {
      throw ApiException(
        'Koneksi ke server timeout. Periksa Server URL dan jaringan Anda.',
      );
    } catch (_) {
      throw ApiException(
        'Tidak dapat terhubung ke server. Periksa Server URL dan jaringan Anda.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw ApiException(
        'Respons server tidak valid.',
        statusCode: response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        'Format respons server tidak dikenal.',
        statusCode: response.statusCode,
      );
    }

    final bool success = decoded['success'] == true;
    if (response.statusCode >= 200 && response.statusCode < 300 && success) {
      return decoded['data'];
    }

    final String message = (decoded['message'] ?? '').toString().trim();
    throw ApiException(
      message.isEmpty ? 'Terjadi kesalahan pada server.' : message,
      statusCode: response.statusCode,
      data: decoded['data'],
    );
  }

  /// Login admin. Mengembalikan data berisi `api_token` dan `admin`.
  Future<Map<String, dynamic>> login(String username, String password) async {
    final dynamic data = await post(
      ApiEndpoints.login,
      body: <String, dynamic>{'username': username, 'password': password},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format data login tidak valid.');
    }
    return data;
  }

  /// Ambil profil admin aktif (validasi token).
  Future<Map<String, dynamic>> me() async {
    final dynamic data = await get(ApiEndpoints.me);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format data profil tidak valid.');
    }
    return data;
  }

  /// Logout dan hapus token aktif di server.
  Future<void> logout() async {
    await post(ApiEndpoints.logout);
  }

  // ---------------------------------------------------------------------------
  // Kategori
  // ---------------------------------------------------------------------------

  Future<List<CategoryModel>> fetchCategories() async {
    final dynamic data = await get(ApiEndpoints.categories);
    if (data is! List) {
      throw ApiException('Format data kategori tidak valid.');
    }
    return data.map((dynamic item) {
      if (item is! Map<String, dynamic>) {
        throw ApiException('Format data kategori tidak valid.');
      }
      return CategoryModel.fromJson(item);
    }).toList();
  }

  Future<CategoryModel> createCategory(String name) async {
    final dynamic data = await post(
      ApiEndpoints.categoryStore,
      body: <String, dynamic>{'name': name},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons kategori tidak valid.');
    }
    return CategoryModel.fromJson(data);
  }

  Future<CategoryModel> updateCategory(int id, String name) async {
    final dynamic data = await post(
      ApiEndpoints.categoryUpdate,
      body: <String, dynamic>{'id': id, 'name': name},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons kategori tidak valid.');
    }
    return CategoryModel.fromJson(data);
  }

  Future<void> deleteCategory(int id) async {
    await post(ApiEndpoints.categoryDelete, body: <String, dynamic>{'id': id});
  }

  // ---------------------------------------------------------------------------
  // Produk & varian
  // ---------------------------------------------------------------------------

  Future<List<ProductModel>> fetchProducts({
    String? search,
    int? categoryId,
  }) async {
    final Map<String, String> query = <String, String>{};
    final String keyword = (search ?? '').trim();
    if (keyword.isNotEmpty) {
      query['search'] = keyword;
    }
    if (categoryId != null && categoryId > 0) {
      query['category_id'] = categoryId.toString();
    }

    final dynamic data = await get(
      ApiEndpoints.products,
      query: query.isEmpty ? null : query,
    );
    if (data is! List) {
      throw ApiException('Format data produk tidak valid.');
    }
    return data.map((dynamic item) {
      if (item is! Map<String, dynamic>) {
        throw ApiException('Format data produk tidak valid.');
      }
      return ProductModel.fromJson(item);
    }).toList();
  }

  Future<ProductModel> createProduct(Map<String, dynamic> payload) async {
    final dynamic data = await post(ApiEndpoints.productStore, body: payload);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons produk tidak valid.');
    }
    return ProductModel.fromJson(data);
  }

  Future<ProductModel> updateProduct(
    int id,
    Map<String, dynamic> payload,
  ) async {
    final dynamic data = await post(
      ApiEndpoints.productUpdate,
      body: <String, dynamic>{'id': id, ...payload},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons produk tidak valid.');
    }
    return ProductModel.fromJson(data);
  }

  Future<void> deleteProduct(int id) async {
    await post(ApiEndpoints.productDelete, body: <String, dynamic>{'id': id});
  }

  // ---------------------------------------------------------------------------
  // Transaksi & pengaturan toko
  // ---------------------------------------------------------------------------

  Future<TransactionModel> createTransaction(
    Map<String, dynamic> payload,
  ) async {
    final dynamic data = await post(
      ApiEndpoints.transactionStore,
      body: payload,
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons transaksi tidak valid.');
    }
    return TransactionModel.fromJson(data);
  }

  Future<List<TransactionModel>> fetchTransactions({
    DateTime? startDate,
    DateTime? endDate,
    String? paymentMethod,
    String? search,
    int page = 1,
    int limit = 200,
  }) async {
    final Map<String, String> query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (startDate != null) {
      query['start_date'] = _formatDate(startDate);
    }
    if (endDate != null) {
      query['end_date'] = _formatDate(endDate);
    }
    final String method = (paymentMethod ?? '').trim();
    if (method.isNotEmpty) {
      query['payment_method'] = method;
    }
    final String keyword = (search ?? '').trim();
    if (keyword.isNotEmpty) {
      query['search'] = keyword;
    }

    final dynamic data = await get(ApiEndpoints.transactions, query: query);
    if (data is! List) {
      throw ApiException('Format data transaksi tidak valid.');
    }
    return data.map((dynamic item) {
      if (item is! Map<String, dynamic>) {
        throw ApiException('Format data transaksi tidak valid.');
      }
      return TransactionModel.fromJson(item);
    }).toList();
  }

  Future<TransactionModel> fetchTransaction(int id) async {
    final dynamic data = await get(
      ApiEndpoints.transactionShow,
      query: <String, String>{'id': id.toString()},
    );
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format detail transaksi tidak valid.');
    }
    return TransactionModel.fromJson(data);
  }

  Future<ReportModel> fetchReportSummary({
    required ReportPeriodType period,
    DateTime? date,
    DateTime? month,
  }) async {
    final Map<String, String> query = <String, String>{
      'period': period.apiValue,
    };
    if (period == ReportPeriodType.daily) {
      query['date'] = _formatDate(date ?? DateTime.now());
    } else {
      query['month'] = _formatMonth(month ?? DateTime.now());
    }

    final dynamic data = await get(ApiEndpoints.reportSummary, query: query);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format data laporan tidak valid.');
    }
    return ReportModel.fromJson(data);
  }

  Future<StoreSettingsModel> fetchStoreSettings() async {
    final dynamic data = await get(ApiEndpoints.settings);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format data pengaturan toko tidak valid.');
    }
    return StoreSettingsModel.fromJson(data);
  }

  Future<StoreSettingsModel> updateStoreSettings(
    Map<String, dynamic> payload,
  ) async {
    final dynamic data = await post(ApiEndpoints.settingsUpdate, body: payload);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Format respons pengaturan toko tidak valid.');
    }
    return StoreSettingsModel.fromJson(data);
  }

  static String _formatDate(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  static String _formatMonth(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}';
  }

  void dispose() {
    _client.close();
  }
}
