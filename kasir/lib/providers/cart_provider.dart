import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/models/cart_item.dart';
import '../data/models/product_model.dart';
import '../data/models/product_variant_model.dart';

/// Tipe diskon transaksi.
enum CartDiscountType { none, nominal, percent }

extension CartDiscountTypeX on CartDiscountType {
  String get label {
    switch (this) {
      case CartDiscountType.none:
        return 'Tanpa Diskon';
      case CartDiscountType.nominal:
        return 'Nominal (Rp)';
      case CartDiscountType.percent:
        return 'Persen (%)';
    }
  }

  String get shortLabel {
    switch (this) {
      case CartDiscountType.none:
        return 'Tanpa';
      case CartDiscountType.nominal:
        return 'Rp';
      case CartDiscountType.percent:
        return '%';
    }
  }
}

/// Hasil penambahan item ke keranjang.
enum CartAddResult { added, outOfStock, exceedsStock }

/// Provider keranjang belanja POS.
class CartProvider extends ChangeNotifier {
  final Map<int, CartItem> _items = <int, CartItem>{};

  CartDiscountType _discountType = CartDiscountType.none;
  double _discountValue = 0;
  double _defaultTaxPercent = 0;
  double? _taxPercent;
  bool _taxTouched = false;

  List<CartItem> get items => List<CartItem>.unmodifiable(_items.values);
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;
  int get lineCount => _items.length;

  int get itemCount {
    return _items.values.fold<int>(0, (int total, CartItem item) {
      return total + item.qty;
    });
  }

  CartDiscountType get discountType => _discountType;
  double get discountValue => _discountValue;
  double get taxPercent =>
      (_taxPercent ?? _defaultTaxPercent).clamp(0, 100).toDouble();
  bool get isTaxCustomized => _taxTouched;

  int qtyForVariant(int variantId) => _items[variantId]?.qty ?? 0;

  double get subtotal {
    return _round2(
      _items.values.fold<double>(
        0,
        (double total, CartItem item) => total + item.lineSubtotal,
      ),
    );
  }

  double get discountAmount {
    final double sub = subtotal;
    if (sub <= 0 || _discountType == CartDiscountType.none) {
      return 0;
    }
    if (_discountType == CartDiscountType.nominal) {
      return _round2(math.min(_discountValue, sub));
    }
    final double amount = sub * (_discountValue / 100);
    return _round2(math.min(amount, sub));
  }

  double get taxableAmount {
    return _round2(math.max(0, subtotal - discountAmount));
  }

  double get taxAmount {
    return _round2(taxableAmount * (taxPercent / 100));
  }

  double get grandTotal => _round2(taxableAmount + taxAmount);

  double get totalCost {
    return _round2(
      _items.values.fold<double>(
        0,
        (double total, CartItem item) => total + item.lineCost,
      ),
    );
  }

  /// Pajak tidak dihitung sebagai profit; diskon mengurangi profit bersih.
  double get totalProfit => _round2(taxableAmount - totalCost);

  CartAddResult addVariant(
    ProductModel product,
    ProductVariantModel variant, {
    int qty = 1,
  }) {
    if (variant.stock <= 0) {
      return CartAddResult.outOfStock;
    }

    final CartItem? existing = _items[variant.id];
    final int currentQty = existing?.qty ?? 0;
    if (currentQty + qty > variant.stock) {
      return CartAddResult.exceedsStock;
    }

    _items[variant.id] = CartItem(
      productId: product.id,
      productName: product.name,
      categoryName: product.categoryName,
      variantId: variant.id,
      variantName: variant.variantName,
      costPrice: variant.costPrice,
      sellPrice: variant.sellPrice,
      stock: variant.stock,
      qty: currentQty + qty,
    );
    notifyListeners();
    return CartAddResult.added;
  }

  bool increment(int variantId) {
    final CartItem? item = _items[variantId];
    if (item == null || item.qty >= item.stock) {
      return false;
    }
    _items[variantId] = item.copyWith(qty: item.qty + 1);
    notifyListeners();
    return true;
  }

  bool decrement(int variantId) {
    final CartItem? item = _items[variantId];
    if (item == null || item.qty <= 1) {
      return false;
    }
    _items[variantId] = item.copyWith(qty: item.qty - 1);
    notifyListeners();
    return true;
  }

  bool setQty(int variantId, int qty) {
    final CartItem? item = _items[variantId];
    if (item == null) {
      return false;
    }
    if (qty <= 0) {
      _items.remove(variantId);
      notifyListeners();
      return true;
    }
    if (qty > item.stock) {
      return false;
    }
    if (qty == item.qty) {
      return true;
    }
    _items[variantId] = item.copyWith(qty: qty);
    notifyListeners();
    return true;
  }

  void remove(int variantId) {
    if (_items.remove(variantId) != null) {
      notifyListeners();
    }
  }

  void setDiscountType(CartDiscountType type) {
    if (_discountType == type) {
      return;
    }
    _discountType = type;
    _discountValue = 0;
    notifyListeners();
  }

  void setDiscountValue(double value) {
    _discountValue = math.max(0, value);
    notifyListeners();
  }

  void setTaxPercent(double value) {
    _taxPercent = value.clamp(0, 100).toDouble();
    _taxTouched = true;
    notifyListeners();
  }

  /// Terapkan pajak default dari pengaturan toko bila kasir belum mengubahnya.
  void applyDefaultTaxPercent(double value) {
    final double clamped = value.clamp(0, 100).toDouble();
    final bool changed = clamped != _defaultTaxPercent;
    _defaultTaxPercent = clamped;
    if (changed && !_taxTouched) {
      notifyListeners();
    }
  }

  /// Sesuaikan qty/stok item setelah server mengembalikan konflik stok 409.
  void applyStockConflict(int variantId, int availableStock) {
    final CartItem? item = _items[variantId];
    if (item == null) {
      return;
    }
    if (availableStock <= 0) {
      _items.remove(variantId);
    } else {
      _items[variantId] = item.copyWith(
        stock: availableStock,
        qty: math.min(item.qty, availableStock),
      );
    }
    notifyListeners();
  }

  Map<String, dynamic> buildPayload({
    required String paymentMethod,
    required double cashReceived,
  }) {
    return <String, dynamic>{
      'items': _items.values
          .map(
            (CartItem item) => <String, dynamic>{
              'product_variant_id': item.variantId,
              'qty': item.qty,
            },
          )
          .toList(),
      'discount_type': _discountType.name,
      'discount_value': _discountType == CartDiscountType.none
          ? 0
          : _round2(_discountValue),
      'tax_percent': _round2(taxPercent),
      'payment_method': paymentMethod,
      'cash_received': paymentMethod == 'cash'
          ? _round2(math.max(0, cashReceived))
          : 0,
    };
  }

  /// Kosongkan keranjang dan reset diskon/pajak untuk transaksi berikutnya.
  void clear() {
    _items.clear();
    _discountType = CartDiscountType.none;
    _discountValue = 0;
    _taxPercent = null;
    _taxTouched = false;
    notifyListeners();
  }

  double _round2(num value) {
    return (value * 100).roundToDouble() / 100;
  }
}
