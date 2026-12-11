/// Item keranjang belanja, unik per `product_variant_id`.
class CartItem {
  const CartItem({
    required this.productId,
    required this.productName,
    this.categoryName,
    required this.variantId,
    required this.variantName,
    required this.costPrice,
    required this.sellPrice,
    required this.stock,
    required this.qty,
  });

  final int productId;
  final String productName;
  final String? categoryName;
  final int variantId;
  final String variantName;
  final double costPrice;
  final double sellPrice;
  final int stock;
  final int qty;

  double get lineSubtotal => sellPrice * qty;

  double get lineCost => costPrice * qty;

  /// Nama yang ditampilkan pada keranjang/struk.
  String get displayName {
    if (variantName.trim().isEmpty || variantName.toLowerCase() == 'standar') {
      return productName;
    }
    return '$productName - $variantName';
  }

  CartItem copyWith({
    int? stock,
    int? qty,
    double? costPrice,
    double? sellPrice,
  }) {
    return CartItem(
      productId: productId,
      productName: productName,
      categoryName: categoryName,
      variantId: variantId,
      variantName: variantName,
      costPrice: costPrice ?? this.costPrice,
      sellPrice: sellPrice ?? this.sellPrice,
      stock: stock ?? this.stock,
      qty: qty ?? this.qty,
    );
  }
}
