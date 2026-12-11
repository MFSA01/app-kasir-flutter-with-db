/// Pengaturan toko dari `GET /api/settings/show.php`.
class StoreSettingsModel {
  const StoreSettingsModel({
    required this.storeName,
    this.storeAddress,
    this.storePhone,
    this.receiptFooter,
    this.defaultTaxPercent = 0,
    this.updatedAt,
  });

  final String storeName;
  final String? storeAddress;
  final String? storePhone;
  final String? receiptFooter;
  final double defaultTaxPercent;
  final String? updatedAt;

  factory StoreSettingsModel.fromJson(Map<String, dynamic> json) {
    return StoreSettingsModel(
      storeName: (json['store_name'] ?? 'Toko').toString(),
      storeAddress: json['store_address']?.toString(),
      storePhone: json['store_phone']?.toString(),
      receiptFooter: json['receipt_footer']?.toString(),
      defaultTaxPercent: (json['default_tax_percent'] as num?)?.toDouble() ?? 0,
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toUpdatePayload() {
    return <String, dynamic>{
      'store_name': storeName,
      'store_address': storeAddress,
      'store_phone': storePhone,
      'receipt_footer': receiptFooter,
      'default_tax_percent': defaultTaxPercent,
    };
  }

  static const StoreSettingsModel fallback = StoreSettingsModel(
    storeName: 'Toko',
    receiptFooter: 'Terima kasih telah berbelanja!',
  );
}
