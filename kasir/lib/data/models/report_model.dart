/// Periode laporan yang didukung backend.
enum ReportPeriodType { daily, monthly }

extension ReportPeriodTypeX on ReportPeriodType {
  String get apiValue => name;

  String get label {
    switch (this) {
      case ReportPeriodType.daily:
        return 'Harian';
      case ReportPeriodType.monthly:
        return 'Bulanan';
    }
  }
}

/// Rentang tanggal laporan dari server.
class ReportPeriodModel {
  const ReportPeriodModel({
    required this.type,
    required this.label,
    required this.start,
    required this.end,
  });

  final String type;
  final String label;
  final String start;
  final String end;

  factory ReportPeriodModel.fromJson(Map<String, dynamic> json) {
    return ReportPeriodModel(
      type: (json['type'] ?? 'daily').toString(),
      label: (json['label'] ?? '').toString(),
      start: (json['start'] ?? '').toString(),
      end: (json['end'] ?? '').toString(),
    );
  }
}

/// Angka ringkasan laporan.
class ReportSummaryModel {
  const ReportSummaryModel({
    required this.totalRevenue,
    required this.totalProfit,
    required this.totalCost,
    required this.transactionCount,
    required this.itemsSold,
    required this.itemsRevenue,
  });

  final double totalRevenue;
  final double totalProfit;
  final double totalCost;
  final int transactionCount;
  final int itemsSold;
  final double itemsRevenue;

  factory ReportSummaryModel.fromJson(Map<String, dynamic> json) {
    return ReportSummaryModel(
      totalRevenue: (json['total_revenue'] as num?)?.toDouble() ?? 0,
      totalProfit: (json['total_profit'] as num?)?.toDouble() ?? 0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0,
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
      itemsSold: (json['items_sold'] as num?)?.toInt() ?? 0,
      itemsRevenue: (json['items_revenue'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Omzet per metode pembayaran.
class PaymentMethodReportModel {
  const PaymentMethodReportModel({
    required this.method,
    required this.label,
    required this.transactionCount,
    required this.total,
  });

  final String method;
  final String label;
  final int transactionCount;
  final double total;

  factory PaymentMethodReportModel.fromJson(Map<String, dynamic> json) {
    return PaymentMethodReportModel(
      method: (json['method'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Produk/varian terlaris pada periode laporan.
class TopProductReportModel {
  const TopProductReportModel({
    required this.productName,
    required this.variantName,
    required this.qtySold,
    required this.revenue,
  });

  final String productName;
  final String variantName;
  final int qtySold;
  final double revenue;

  factory TopProductReportModel.fromJson(Map<String, dynamic> json) {
    return TopProductReportModel(
      productName: (json['product_name'] ?? '').toString(),
      variantName: (json['variant_name'] ?? 'Standar').toString(),
      qtySold: (json['qty_sold'] as num?)?.toInt() ?? 0,
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
    );
  }

  String get displayName {
    if (variantName.trim().isEmpty || variantName.toLowerCase() == 'standar') {
      return productName;
    }
    return '$productName - $variantName';
  }
}

/// Data lengkap `GET /api/reports/summary.php`.
class ReportModel {
  const ReportModel({
    required this.period,
    required this.summary,
    required this.paymentMethods,
    required this.topProducts,
  });

  final ReportPeriodModel period;
  final ReportSummaryModel summary;
  final List<PaymentMethodReportModel> paymentMethods;
  final List<TopProductReportModel> topProducts;

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawPeriod =
        (json['period'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> rawSummary =
        (json['summary'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<dynamic> rawPayments =
        (json['payment_methods'] as List<dynamic>?) ?? const <dynamic>[];
    final List<dynamic> rawTopProducts =
        (json['top_products'] as List<dynamic>?) ?? const <dynamic>[];

    return ReportModel(
      period: ReportPeriodModel.fromJson(rawPeriod),
      summary: ReportSummaryModel.fromJson(rawSummary),
      paymentMethods: rawPayments
          .whereType<Map<String, dynamic>>()
          .map(PaymentMethodReportModel.fromJson)
          .toList(),
      topProducts: rawTopProducts
          .whereType<Map<String, dynamic>>()
          .map(TopProductReportModel.fromJson)
          .toList(),
    );
  }
}
