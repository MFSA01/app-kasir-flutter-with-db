import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/store_settings_model.dart';
import '../../data/models/transaction_model.dart';
import '../../data/services/pdf_receipt_service.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/receipt_document_widget.dart';

/// Struk transaksi setelah checkout atau dari riwayat.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({
    super.key,
    required this.transaction,
    this.fromCheckout = true,
  });

  final TransactionModel transaction;
  final bool fromCheckout;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final PdfReceiptService _receiptService = PdfReceiptService();
  bool _sharing = false;

  StoreSettingsModel get _settings =>
      context.read<SettingsProvider>().settings ?? StoreSettingsModel.fallback;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _printThermal() async {
    final PrinterProvider printer = context.read<PrinterProvider>();
    final bool ok = await printer.printTransaction(
      transaction: widget.transaction,
      settings: _settings,
    );
    if (!mounted) {
      return;
    }
    final String message = ok
        ? 'Struk berhasil dikirim ke printer.'
        : printer.error ?? 'Gagal mencetak struk.';
    printer.clearError();
    _showMessage(message);
  }

  Future<void> _share({required bool pdf}) async {
    if (_sharing) {
      return;
    }
    setState(() => _sharing = true);
    try {
      if (pdf) {
        await _receiptService.sharePdf(
          context: context,
          transaction: widget.transaction,
          settings: _settings,
        );
      } else {
        await _receiptService.sharePng(
          context: context,
          transaction: widget.transaction,
          settings: _settings,
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Gagal menyiapkan struk untuk dibagikan.');
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final PrinterProvider printer = context.watch<PrinterProvider>();
    final StoreSettingsModel settings =
        context.watch<SettingsProvider>().settings ??
        StoreSettingsModel.fallback;
    final bool busy = _sharing || printer.printing;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.fromCheckout ? 'Struk Transaksi' : 'Detail Transaksi',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (widget.fromCheckout) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.successBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                    size: 26,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Transaksi Berhasil',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Struk berhasil disimpan.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: ReceiptDocumentWidget(
              transaction: widget.transaction,
              settings: settings,
            ),
          ),
          if (!printer.hasPrinter) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Printer thermal belum diatur. Buka menu Pengaturan '
                      'untuk memilih printer Bluetooth.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: busy ? null : _printThermal,
                  icon: printer.printing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(Icons.print_outlined, size: 20),
                  label: const Text('Cetak Printer Thermal'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : () => _share(pdf: false),
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: const Text(
                        'Share Gambar (WA)',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : () => _share(pdf: true),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text(
                        'Share PDF (WA)',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (widget.fromCheckout)
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('Transaksi Baru'),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Kembali'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
