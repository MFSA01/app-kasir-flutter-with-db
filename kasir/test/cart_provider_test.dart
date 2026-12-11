import 'package:flutter_test/flutter_test.dart';
import 'package:kasir/data/models/product_model.dart';
import 'package:kasir/data/models/product_variant_model.dart';
import 'package:kasir/providers/cart_provider.dart';

void main() {
  const ProductModel product = ProductModel(id: 1, name: 'Kopi');
  const ProductVariantModel variant = ProductVariantModel(
    id: 10,
    productId: 1,
    variantName: 'Standar',
    costPrice: 10000,
    sellPrice: 15000,
    stock: 5,
  );

  test('menghitung diskon persen, pajak, grand total, dan profit', () {
    final CartProvider cart = CartProvider()
      ..applyDefaultTaxPercent(11)
      ..addVariant(product, variant, qty: 2)
      ..setDiscountType(CartDiscountType.percent)
      ..setDiscountValue(10);

    expect(cart.itemCount, 2);
    expect(cart.subtotal, 30000);
    expect(cart.discountAmount, 3000);
    expect(cart.taxableAmount, 27000);
    expect(cart.taxAmount, 2970);
    expect(cart.grandTotal, 29970);
    expect(cart.totalCost, 20000);
    expect(cart.totalProfit, 7000);

    final Map<String, dynamic> payload = cart.buildPayload(
      paymentMethod: 'cash',
      cashReceived: 50000,
    );
    expect(payload['discount_type'], 'percent');
    expect(payload['tax_percent'], 11);
    expect(payload['cash_received'], 50000);
    expect((payload['items'] as List<dynamic>).first, <String, dynamic>{
      'product_variant_id': 10,
      'qty': 2,
    });
  });

  test('diskon nominal dibatasi subtotal', () {
    final CartProvider cart = CartProvider()
      ..addVariant(product, variant)
      ..setDiscountType(CartDiscountType.nominal)
      ..setDiscountValue(50000);

    expect(cart.subtotal, 15000);
    expect(cart.discountAmount, 15000);
    expect(cart.taxableAmount, 0);
    expect(cart.grandTotal, 0);
  });

  test('qty tidak boleh melebihi stok dan konflik stok menyesuaikan qty', () {
    final CartProvider cart = CartProvider()
      ..addVariant(product, variant, qty: 4);

    expect(cart.setQty(10, 6), isFalse);
    expect(cart.qtyForVariant(10), 4);
    expect(cart.increment(10), isTrue);
    expect(cart.increment(10), isFalse);
    expect(cart.qtyForVariant(10), 5);

    cart.applyStockConflict(10, 3);
    expect(cart.qtyForVariant(10), 3);

    cart.applyStockConflict(10, 0);
    expect(cart.isEmpty, isTrue);
  });
}
