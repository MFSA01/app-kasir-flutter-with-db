import 'package:flutter/foundation.dart';

import '../data/models/category_model.dart';
import '../data/models/product_model.dart';
import '../data/services/api_service.dart';

/// Provider untuk kategori, produk, varian, dan stok.
class ProductProvider extends ChangeNotifier {
  ProductProvider(this._api);

  ApiService _api;

  List<CategoryModel> _categories = <CategoryModel>[];
  List<ProductModel> _products = <ProductModel>[];
  bool _loadingProducts = false;
  bool _loadingCategories = false;
  bool _saving = false;
  String? _error;
  String _search = '';
  int? _selectedCategoryId;
  int _productsRequestId = 0;

  List<CategoryModel> get categories => _categories;
  List<ProductModel> get products => _products;
  bool get loadingProducts => _loadingProducts;
  bool get loadingCategories => _loadingCategories;
  bool get saving => _saving;
  String? get error => _error;
  String get search => _search;
  int? get selectedCategoryId => _selectedCategoryId;
  bool get hasActiveFilter =>
      _search.trim().isNotEmpty || _selectedCategoryId != null;

  /// Ganti instance ApiService (dipakai ProxyProvider bila perlu).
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

  // ---------------------------------------------------------------------------
  // Kategori CRUD
  // ---------------------------------------------------------------------------

  Future<bool> createCategory(String name) {
    return _mutate(() async {
      await _api.createCategory(name);
    });
  }

  Future<bool> updateCategory(int id, String name) {
    return _mutate(() async {
      await _api.updateCategory(id, name);
    });
  }

  Future<bool> deleteCategory(int id) {
    return _mutate(() async {
      await _api.deleteCategory(id);
      if (_selectedCategoryId == id) {
        _selectedCategoryId = null;
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Produk CRUD
  // ---------------------------------------------------------------------------

  Future<bool> saveProduct({int? id, required Map<String, dynamic> payload}) {
    return _mutate(() async {
      if (id == null) {
        await _api.createProduct(payload);
      } else {
        await _api.updateProduct(id, payload);
      }
    });
  }

  Future<bool> deleteProduct(int id) {
    return _mutate(() async {
      await _api.deleteProduct(id);
    });
  }

  /// Jalankan aksi tulis, lalu muat ulang kategori & produk.
  Future<bool> _mutate(Future<void> Function() action) async {
    _saving = true;
    _error = null;
    notifyListeners();

    try {
      await action();
      await refresh();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Terjadi kesalahan. Silakan coba lagi.';
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  /// Kosongkan cache & filter, mis. saat sesi baru dimulai.
  void resetState() {
    _productsRequestId++;
    _categories = <CategoryModel>[];
    _products = <ProductModel>[];
    _loadingProducts = false;
    _loadingCategories = false;
    _saving = false;
    _error = null;
    _search = '';
    _selectedCategoryId = null;
    notifyListeners();
  }
}
