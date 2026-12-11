/// Model varian produk.
class ProductVariantModel {
  const ProductVariantModel({
    required this.id,
    required this.productId,
    required this.variantName,
    this.sku,
    required this.costPrice,
    required this.sellPrice,
    required this.stock,
    this.isActive = true,
  });

  final int id;
  final int productId;
  final String variantName;
  final String? sku;
  final double costPrice;
  final double sellPrice;
  final int stock;
  final bool isActive;

  factory ProductVariantModel.fromJson(Map<String, dynamic> json) {
    return ProductVariantModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      productId: (json['product_id'] as num?)?.toInt() ?? 0,
      variantName: (json['variant_name'] ?? 'Standar').toString(),
      sku: json['sku']?.toString(),
      costPrice: (json['cost_price'] as num?)?.toDouble() ?? 0,
      sellPrice: (json['sell_price'] as num?)?.toDouble() ?? 0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] == null
          ? true
          : json['is_active'] == true || json['is_active'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'variant_name': variantName,
      'sku': sku,
      'cost_price': costPrice,
      'sell_price': sellPrice,
      'stock': stock,
      'is_active': isActive,
    };
  }
}
