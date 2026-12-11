import '../../core/utils/currency_formatter.dart';
import 'product_variant_model.dart';

/// Model produk beserta daftar variannya.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    this.categoryId,
    this.categoryName,
    this.description,
    this.isActive = true,
    this.variants = const <ProductVariantModel>[],
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String name;
  final int? categoryId;
  final String? categoryName;
  final String? description;
  final bool isActive;
  final List<ProductVariantModel> variants;
  final String? createdAt;
  final String? updatedAt;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawVariants =
        (json['variants'] as List<dynamic>?) ?? const <dynamic>[];

    return ProductModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      categoryId: (json['category_id'] as num?)?.toInt(),
      categoryName: json['category_name']?.toString(),
      description: json['description']?.toString(),
      isActive: json['is_active'] == null
          ? true
          : json['is_active'] == true || json['is_active'] == 1,
      variants: rawVariants
          .whereType<Map<String, dynamic>>()
          .map(ProductVariantModel.fromJson)
          .toList(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  List<ProductVariantModel> get activeVariants {
    return variants.where((ProductVariantModel v) => v.isActive).toList();
  }

  int get variantCount => activeVariants.length;

  int get totalStock {
    return activeVariants.fold<int>(
      0,
      (int total, ProductVariantModel v) => total + v.stock,
    );
  }

  double get minSellPrice {
    if (activeVariants.isEmpty) {
      return 0;
    }
    return activeVariants
        .map((ProductVariantModel v) => v.sellPrice)
        .reduce((double a, double b) => a < b ? a : b);
  }

  double get maxSellPrice {
    if (activeVariants.isEmpty) {
      return 0;
    }
    return activeVariants
        .map((ProductVariantModel v) => v.sellPrice)
        .reduce((double a, double b) => a > b ? a : b);
  }

  /// "Rp 15.000" untuk satu harga, atau "Rp 15.000 - Rp 20.000".
  String get priceLabel {
    if (activeVariants.isEmpty) {
      return CurrencyFormatter.format(0);
    }
    if (minSellPrice == maxSellPrice) {
      return CurrencyFormatter.format(minSellPrice);
    }
    return '${CurrencyFormatter.format(minSellPrice)} - '
        '${CurrencyFormatter.format(maxSellPrice)}';
  }

  /// Ada varian aktif dengan stok habis.
  bool get hasOutOfStock {
    return activeVariants.any((ProductVariantModel v) => v.stock <= 0);
  }

  /// Ada varian aktif dengan stok menipis (1..5).
  bool get hasLowStock {
    return activeVariants.any(
      (ProductVariantModel v) => v.stock > 0 && v.stock <= 5,
    );
  }

  /// Produk dengan tepat satu varian bernama "Standar".
  bool get isSingleStandardVariant {
    return activeVariants.length == 1 &&
        activeVariants.first.variantName.toLowerCase() == 'standar';
  }
}
