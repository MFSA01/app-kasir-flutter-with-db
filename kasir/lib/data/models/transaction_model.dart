/// Item transaksi hasil penyimpanan di server (snapshot).
class TransactionItemModel {
  const TransactionItemModel({
    required this.id,
    required this.transactionId,
    this.productVariantId,
    required this.productNameSnapshot,
    required this.variantNameSnapshot,
    required this.qty,
    required this.costPriceSnapshot,
    required this.sellPriceSnapshot,
    required this.subtotal,
    required this.profit,
  });

  final int id;
  final int transactionId;
  final int? productVariantId;
  final String productNameSnapshot;
  final String variantNameSnapshot;
  final int qty;
  final double costPriceSnapshot;
  final double sellPriceSnapshot;
  final double subtotal;
  final double profit;

  factory TransactionItemModel.fromJson(Map<String, dynamic> json) {
    return TransactionItemModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      transactionId: (json['transaction_id'] as num?)?.toInt() ?? 0,
      productVariantId: (json['product_variant_id'] as num?)?.toInt(),
      productNameSnapshot: (json['product_name_snapshot'] ?? '').toString(),
      variantNameSnapshot: (json['variant_name_snapshot'] ?? 'Standar')
          .toString(),
      qty: (json['qty'] as num?)?.toInt() ?? 0,
      costPriceSnapshot: (json['cost_price_snapshot'] as num?)?.toDouble() ?? 0,
      sellPriceSnapshot: (json['sell_price_snapshot'] as num?)?.toDouble() ?? 0,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      profit: (json['profit'] as num?)?.toDouble() ?? 0,
    );
  }

  String get displayName {
    if (variantNameSnapshot.trim().isEmpty ||
        variantNameSnapshot.toLowerCase() == 'standar') {
      return productNameSnapshot;
    }
    return '$productNameSnapshot - $variantNameSnapshot';
  }
}

/// Transaksi POS lengkap beserta item.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.invoiceNumber,
    required this.adminId,
    this.adminName,
    required this.subtotal,
    required this.discountType,
    required this.discountValue,
    required this.discountAmount,
    required this.taxPercent,
    required this.taxAmount,
    required this.grandTotal,
    required this.totalCost,
    required this.totalProfit,
    required this.paymentMethod,
    required this.cashReceived,
    required this.changeAmount,
    this.itemQty = 0,
    this.createdAt,
    this.items = const <TransactionItemModel>[],
  });

  final int id;
  final String invoiceNumber;
  final int adminId;
  final String? adminName;
  final double subtotal;
  final String discountType;
  final double discountValue;
  final double discountAmount;
  final double taxPercent;
  final double taxAmount;
  final double grandTotal;
  final double totalCost;
  final double totalProfit;
  final String paymentMethod;
  final double cashReceived;
  final double changeAmount;
  final int itemQty;
  final String? createdAt;
  final List<TransactionItemModel> items;

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawItems =
        (json['items'] as List<dynamic>?) ?? const <dynamic>[];

    return TransactionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      invoiceNumber: (json['invoice_number'] ?? '').toString(),
      adminId: (json['admin_id'] as num?)?.toInt() ?? 0,
      adminName: json['admin_name']?.toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      discountType: (json['discount_type'] ?? 'none').toString(),
      discountValue: (json['discount_value'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0,
      taxPercent: (json['tax_percent'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0,
      grandTotal: (json['grand_total'] as num?)?.toDouble() ?? 0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0,
      totalProfit: (json['total_profit'] as num?)?.toDouble() ?? 0,
      paymentMethod: (json['payment_method'] ?? 'cash').toString(),
      cashReceived: (json['cash_received'] as num?)?.toDouble() ?? 0,
      changeAmount: (json['change_amount'] as num?)?.toDouble() ?? 0,
      itemQty: (json['item_qty'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at']?.toString(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(TransactionItemModel.fromJson)
          .toList(),
    );
  }

  bool get isCash => paymentMethod == 'cash';

  /// Total qty item. Untuk data daftar memakai `item_qty`; untuk detail
  /// dihitung dari daftar item bila tersedia.
  int get totalItemQty {
    if (items.isEmpty) {
      return itemQty;
    }
    return items.fold<int>(0, (int sum, TransactionItemModel item) {
      return sum + item.qty;
    });
  }

  String get paymentMethodLabel {
    switch (paymentMethod) {
      case 'cash':
        return 'Tunai';
      case 'qris':
        return 'QRIS';
      case 'transfer':
        return 'Transfer';
      default:
        return paymentMethod;
    }
  }

  String get discountTypeLabel {
    switch (discountType) {
      case 'nominal':
        return 'Nominal';
      case 'percent':
        return 'Persen';
      default:
        return 'Tanpa Diskon';
    }
  }
}
