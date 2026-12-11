import 'package:flutter/foundation.dart';

import '../data/models/category_model.dart';
import '../data/models/product_model.dart';
import '../data/services/api_service.dart';

/// Provider katalog khusus layar Kasir (POS).
///
/// Terpisah dari [ProductProvider] agar pencarian/filter POS tidak
/// mengganggu halaman manajemen Produk.
class PosProvider extends ChangeNotifier {
  PosProvider(this._api);

  ApiService _api;

  List<CategoryModel> _categories = <CategoryModel>[];
  List<ProductModel> _products = <ProductModel>[];
  bool _loadingProducts = false;
  bool _loadingCategories = false;
  String? _error;
  String _search = '';
  int? _selectedCategoryId;
  int _productsRequestId = 0;

  List<CategoryModel> get categories => _categories;
  List<ProductModel> get products => _products;
  bool get loadingProducts => _loadingProducts;
  bool get loadingCategories => _loadingCategories;
  String? get error => _error;
  String get search => _search;
  int? get selectedCategoryId => _selectedCategoryId;
  bool get hasActiveFilter =>
      _search.trim().isNotEmpty || _selectedCategoryId != null;

  void attachApi(ApiService api) {
    _api = api;
  }

  Future<void> refresh() async {
    await Future.wait(<Future<void>>[loadCategories(), loadProducts()]);
  }

  Future<void> loadCategories() async {
    _loadingCategories = true;
    notifyListeners();
    try {
      _categories = await _api.fetchCategories();
      _error = null;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Gagal memuat kategori.';
    } finally {
      _loadingCategories = false;
      notifyListeners();
    }
  }

  Future<void> loadProducts() async {
    final int requestId = ++_productsRequestId;
    _loadingProducts = true;
    notifyListeners();

    try {
      final List<ProductModel> result = await _api.fetchProducts(
        search: _search,
        categoryId: _selectedCategoryId,
      );
      if (requestId != _productsRequestId) {
        return;
      }
      _products = result;
      _error = null;
    } on ApiException catch (e) {
      if (requestId != _productsRequestId) {
        return;
      }
      _error = e.message;
    } catch (_) {
      if (requestId != _productsRequestId) {
        return;
      }
      _error = 'Gagal memuat produk.';
    } finally {
      if (requestId == _productsRequestId) {
        _loadingProducts = false;
        notifyListeners();
      }
    }
  }

  Future<void> setSearch(String value) async {
    final String keyword = value.trim();
    if (keyword == _search) {
      return;
    }
    _search = keyword;
    notifyListeners();
    await loadProducts();
  }

  Future<void> selectCategory(int? categoryId) async {
    if (_selectedCategoryId == categoryId) {
      return;
    }
    _selectedCategoryId = categoryId;
    notifyListeners();
    await loadProducts();
  }

  Future<void> clearFilters() async {
    if (!hasActiveFilter) {
      return;
    }
    _search = '';
    _selectedCategoryId = null;
    notifyListeners();
    await loadProducts();
  }

  void resetState() {
    _productsRequestId++;
    _categories = <CategoryModel>[];
    _products = <ProductModel>[];
    _loadingProducts = false;
    _loadingCategories = false;
    _error = null;
    _search = '';
    _selectedCategoryId = null;
    notifyListeners();
  }
}
