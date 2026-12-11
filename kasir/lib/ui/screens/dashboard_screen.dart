import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/report_model.dart';
import '../../providers/report_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/stat_card.dart';
import 'report_screen.dart';

/// Ringkasan performa toko hari ini.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<ReportProvider>().loadDaily(DateTime.now());
      context.read<SettingsProvider>().ensureLoaded();
    });
  }

  Future<void> _refresh() async {
    await context.read<ReportProvider>().loadDaily(DateTime.now());
    if (mounted) {
      await context.read<SettingsProvider>().load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReportProvider provider = context.watch<ReportProvider>();
    final ReportModel? report = provider.report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: provider.loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Laporan lengkap',
            onPressed: () {
              Navigator.of(context).push<void>(ReportScreen.route(context));
            },
            icon: const Icon(Icons.insights_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: report == null
          ? _buildInitialState(provider)
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: <Widget>[
                  _DateBanner(
                    label: DateFormat(
                      'EEEE, d MMMM yyyy',
                      'id_ID',
                    ).format(DateTime.now()),
                  ),
                  if (provider.error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _ErrorBanner(message: provider.error!),
                  ],
                  if (provider.loading) ...<Widget>[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: StatCard(
                          label: 'Omzet',
                          value: CurrencyFormatter.format(
                            report.summary.totalRevenue,
                          ),
                          icon: Icons.payments_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatCard(
                          label: 'Profit Bersih',
                          value: CurrencyFormatter.format(
                            report.summary.totalProfit,
                          ),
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
                  const SizedBox(height: 20),
                  const _SectionLabel('Omzet per Metode Bayar'),
                  const SizedBox(height: 8),
                  _PaymentSummaryCard(payments: report.paymentMethods),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      const Expanded(child: _SectionLabel('5 Produk Terlaris')),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context)
                              .push<void>(ReportScreen.route(context));
                        },
                        child: const Text('Lihat Laporan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _TopProductsCard(products: report.topProducts),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context)
                            .push<void>(ReportScreen.route(context));
                      },
                      icon: const Icon(Icons.insights_outlined, size: 18),
                      label: const Text('Laporan Lengkap'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInitialState(ReportProvider provider) {
    if (provider.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          const SizedBox(height: 80),
          Icon(
            provider.error == null
                ? Icons.space_dashboard_outlined
                : Icons.cloud_off_outlined,
            size: 52,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 14),
          Text(
            provider.error ?? 'Belum ada data ringkasan.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton(
              onPressed: _refresh,
              child: const Text('Coba Lagi'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBanner extends StatelessWidget {
  const _DateBanner({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.storefront_outlined,
            size: 20,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Ringkasan hari ini',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({required this.payments});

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
                  _paymentIcon(payments[i].method),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          payments[i].label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${payments[i].transactionCount} transaksi',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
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

  Widget _paymentIcon(String method) {
    final IconData icon = switch (method) {
      'qris' => Icons.qr_code_rounded,
      'transfer' => Icons.account_balance_outlined,
      _ => Icons.payments_outlined,
    };
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, size: 17, color: AppColors.primary),
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({required this.products});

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
                    width: 24,
                    height: 24,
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
                    child: Text(
                      products[i].displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        '${products[i].qtySold} terjual',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(products[i].revenue),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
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
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
        ],
      ),
    );
  }
}
