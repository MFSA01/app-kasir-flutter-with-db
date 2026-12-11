import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/report_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../widgets/stat_card.dart';

/// Laporan harian/bulanan lengkap.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  static Route<void> route(BuildContext context) {
    return MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<ReportProvider>(
        create: (BuildContext providerContext) =>
            ReportProvider(providerContext.read<AuthProvider>().api)
              ..loadDaily(DateTime.now()),
        child: const ReportScreen(),
      ),
    );
  }

  Future<void> _pickFilter(
    BuildContext context,
    ReportProvider provider,
  ) async {
    if (provider.period == ReportPeriodType.daily) {
      final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: provider.selectedDate,
        firstDate: DateTime(2020),
        lastDate: DateTime(DateTime.now().year + 1, 12, 31),
        helpText: 'Pilih Tanggal Laporan',
        cancelText: 'Batal',
        confirmText: 'Pilih',
      );
      if (picked != null) {
        await provider.selectDate(picked);
      }
      return;
    }

    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _MonthPickerDialog(initial: provider.selectedMonth);
      },
    );
    if (picked != null) {
      await provider.selectMonth(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReportProvider provider = context.watch<ReportProvider>();
    final ReportModel? report = provider.report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: provider.loading ? null : provider.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SegmentedButton<ReportPeriodType>(
                      segments: ReportPeriodType.values
                          .map(
                            (ReportPeriodType type) =>
                                ButtonSegment<ReportPeriodType>(
                                  value: type,
                                  label: Text(type.label),
                                  icon: Icon(
                                    type == ReportPeriodType.daily
                                        ? Icons.today_outlined
                                        : Icons.calendar_month_outlined,
                                    size: 17,
                                  ),
                                ),
                          )
                          .toList(),
                      selected: <ReportPeriodType>{provider.period},
                      showSelectedIcon: false,
                      onSelectionChanged: (Set<ReportPeriodType> selection) {
                        provider.setPeriod(selection.first);
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _pickFilter(context, provider),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.event_outlined,
                              size: 19,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                provider.periodLabel,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.expand_more_rounded,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (provider.loading) ...<Widget>[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                  ],
                ),
              ),
            ),
            if (provider.error != null) ...<Widget>[
              const SizedBox(height: 12),
              _ErrorBanner(message: provider.error!, onRetry: provider.refresh),
            ],
            const SizedBox(height: 16),
            if (report == null && provider.loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (report != null) ...<Widget>[
              _buildMetrics(report),
              const SizedBox(height: 20),
              const _SectionLabel('Omzet per Metode Bayar'),
              const SizedBox(height: 8),
              _PaymentBreakdown(payments: report.paymentMethods),
              const SizedBox(height: 20),
              const _SectionLabel('5 Produk Terlaris'),
              const SizedBox(height: 8),
              _TopProducts(products: report.topProducts),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetrics(ReportModel report) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: StatCard(
                label: 'Omzet',
                value: CurrencyFormatter.format(report.summary.totalRevenue),
                icon: Icons.payments_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Profit Bersih',
                value: CurrencyFormatter.format(report.summary.totalProfit),
                icon: Icons.trending_up_rounded,
                iconColor: AppColors.success,
                iconBackground: AppColors.successBackground,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: StatCard(
                label: 'Total Transaksi',
                value: report.summary.transactionCount.toString(),
                icon: Icons.receipt_long_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Item Terjual',
                value: report.summary.itemsSold.toString(),
                icon: Icons.inventory_2_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PaymentBreakdown extends StatelessWidget {
  const _PaymentBreakdown({required this.payments});

  final List<PaymentMethodReportModel> payments;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: <Widget>[
            for (int i = 0; i < payments.length; i++) ...<Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      payments[i].label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${payments[i].transactionCount} trx',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    CurrencyFormatter.format(payments[i].total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (i != payments.length - 1)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 9),
                  child: Divider(height: 1),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopProducts extends StatelessWidget {
  const _TopProducts({required this.products});

  final List<TopProductReportModel> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'Belum ada produk terjual pada periode ini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: <Widget>[
            for (int i = 0; i < products.length; i++) ...<Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.primary : AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: i == 0 ? AppColors.white : AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          products[i].displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${products[i].qtySold} terjual',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    CurrencyFormatter.format(products[i].revenue),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (i != products.length - 1)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 9),
                  child: Divider(height: 1),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthPickerDialog extends StatefulWidget {
  const _MonthPickerDialog({required this.initial});

  final DateTime initial;

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  static const List<String> _months = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  late int _month;
  late int _year;

  @override
  void initState() {
    super.initState();
    _month = widget.initial.month;
    _year = widget.initial.year;
  }

  @override
  Widget build(BuildContext context) {
    final int currentYear = DateTime.now().year;
    final List<int> years = <int>[
      for (int year = currentYear - 5; year <= currentYear + 1; year++) year,
    ];
    if (!years.contains(_year)) {
      years.add(_year);
      years.sort();
    }

    return AlertDialog(
      title: const Text('Pilih Bulan'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DropdownButtonFormField<int>(
              initialValue: _year,
              decoration: const InputDecoration(labelText: 'Tahun'),
              items: years
                  .map(
                    (int year) => DropdownMenuItem<int>(
                      value: year,
                      child: Text(year.toString()),
                    ),
                  )
                  .toList(),
              onChanged: (int? value) {
                if (value != null) {
                  setState(() => _year = value);
                }
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (int i = 0; i < _months.length; i++)
                  ChoiceChip(
                    label: Text(
                      _months[i],
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _month == i + 1,
                    showCheckmark: false,
                    selectedColor: AppColors.primaryTint,
                    side: BorderSide(
                      color: _month == i + 1
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    onSelected: (_) => setState(() => _month = i + 1),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          onPressed: () {
            Navigator.of(context).pop(DateTime(_year, _month));
          },
          child: const Text('Pilih'),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: AppColors.textSecondary,
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.error,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Ulangi')),
        ],
      ),
    );
  }
}
