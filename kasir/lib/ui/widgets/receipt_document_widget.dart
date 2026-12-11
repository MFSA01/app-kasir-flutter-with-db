import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/store_settings_model.dart';
import '../../data/models/transaction_model.dart';

/// Dokumen struk yang tampil di layar sekaligus dipakai untuk capture PNG/PDF.
class ReceiptDocumentWidget extends StatelessWidget {
  const ReceiptDocumentWidget({
    super.key,
    required this.transaction,
    required this.settings,
  });

  final TransactionModel transaction;
  final StoreSettingsModel settings;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            settings.storeName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          if ((settings.storeAddress ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              settings.storeAddress!.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if ((settings.storePhone ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              settings.storePhone!.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const _ReceiptDivider(),
          _InfoRow(label: 'No. Invoice', value: transaction.invoiceNumber),
          _InfoRow(
            label: 'Tanggal',
            value: AppDateFormatter.fromApi(transaction.createdAt),
          ),
          if ((transaction.adminName ?? '').trim().isNotEmpty)
            _InfoRow(label: 'Kasir', value: transaction.adminName!),
          const _ReceiptDivider(),
          for (final TransactionItemModel item
              in transaction.items) ...<Widget>[
            _ItemRow(item: item),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 2),
          _InfoRow(
            label: 'Subtotal',
            value: CurrencyFormatter.format(transaction.subtotal),
          ),
          if (transaction.discountAmount > 0)
            _InfoRow(
              label: _discountLabel(transaction),
              value: '-${CurrencyFormatter.format(transaction.discountAmount)}',
              valueColor: AppColors.success,
            ),
          if (transaction.taxAmount > 0)
            _InfoRow(
              label: 'Pajak (${_numberText(transaction.taxPercent)}%)',
              value: CurrencyFormatter.format(transaction.taxAmount),
            ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Grand Total',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  CurrencyFormatter.format(transaction.grandTotal),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const _ReceiptDivider(),
          _InfoRow(
            label: 'Metode Bayar',
            value: transaction.paymentMethodLabel,
          ),
          if (transaction.isCash) ...<Widget>[
            _InfoRow(
              label: 'Uang Diterima',
              value: CurrencyFormatter.format(transaction.cashReceived),
            ),
            _InfoRow(
              label: 'Kembalian',
              value: CurrencyFormatter.format(transaction.changeAmount),
              valueColor: AppColors.success,
            ),
          ],
          const _ReceiptDivider(),
          Text(
            (settings.receiptFooter ?? '').trim().isEmpty
                ? 'Terima kasih telah berbelanja!'
                : settings.receiptFooter!.trim(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.4,
              fontStyle: FontStyle.italic,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  String _discountLabel(TransactionModel transaction) {
    if (transaction.discountType == 'percent') {
      return 'Diskon (${_numberText(transaction.discountValue)}%)';
    }
    return 'Diskon';
  }
}

class _ReceiptDivider extends StatelessWidget {
  const _ReceiptDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Divider(height: 1),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final TransactionItemModel item;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                item.displayName,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              CurrencyFormatter.format(item.subtotal),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          '${item.qty} x ${CurrencyFormatter.format(item.sellPriceSnapshot)}',
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _numberText(num value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toString();
}
