import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/cart_item.dart';
import '../../data/models/transaction_model.dart';
import '../../data/services/api_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/pos_provider.dart';
import '../../providers/product_provider.dart';
import 'receipt_screen.dart';

enum PosPaymentMethod { cash, qris, transfer }

extension PosPaymentMethodX on PosPaymentMethod {
  String get apiValue => name;

  String get label {
    switch (this) {
      case PosPaymentMethod.cash:
        return 'Tunai';
      case PosPaymentMethod.qris:
        return 'QRIS';
      case PosPaymentMethod.transfer:
        return 'Transfer';
    }
  }

  IconData get icon {
    switch (this) {
      case PosPaymentMethod.cash:
        return Icons.payments_outlined;
      case PosPaymentMethod.qris:
        return Icons.qr_code_rounded;
      case PosPaymentMethod.transfer:
        return Icons.account_balance_outlined;
    }
  }
}

/// Layar checkout: item, diskon, pajak, metode bayar, lalu simpan transaksi.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _discountController;
  late final TextEditingController _taxController;
  late final TextEditingController _cashController;
  late final CartProvider _cart;

  PosPaymentMethod _paymentMethod = PosPaymentMethod.cash;
  bool _submitting = false;
  bool _taxEdited = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _cart = context.read<CartProvider>();

    final double initialDiscount = _cart.discountType == CartDiscountType.none
        ? 0
        : _cart.discountValue;
    _discountController = TextEditingController(
      text: initialDiscount > 0 ? _numberText(initialDiscount) : '',
    );
    _taxController = TextEditingController(text: _numberText(_cart.taxPercent));
    _cashController = TextEditingController();

    _cart.addListener(_syncTaxFromCart);
  }

  @override
  void dispose() {
    _cart.removeListener(_syncTaxFromCart);
    _discountController.dispose();
    _taxController.dispose();
    _cashController.dispose();
    super.dispose();
  }

  /// Ikuti perubahan pajak default dari pengaturan bila kasir belum mengedit.
  void _syncTaxFromCart() {
    if (_taxEdited) {
      return;
    }
    final String text = _numberText(_cart.taxPercent);
    if (_taxController.text != text) {
      _taxController.text = text;
    }
  }

  double get _cashReceived =>
      CurrencyFormatter.parse(_cashController.text).toDouble();

  double get _changeAmount => _cashReceived - _cart.grandTotal;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _changeDiscountType(CartDiscountType type) {
    if (_cart.discountType == type) {
      return;
    }
    _cart.setDiscountType(type);
    _discountController.clear();
    setState(() {});
  }

  void _setCash(double value) {
    _cashController.text = value.ceil().toString();
    setState(() {});
  }

  String? _validateDiscount(String? value) {
    if (_cart.discountType == CartDiscountType.none) {
      return null;
    }
    final String raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return null;
    }
    final double? parsed = _parseDecimal(raw);
    if (parsed == null || parsed < 0) {
      return 'Nilai diskon tidak valid.';
    }
    if (_cart.discountType == CartDiscountType.nominal &&
        parsed > _cart.subtotal) {
      return 'Diskon melebihi subtotal.';
    }
    if (_cart.discountType == CartDiscountType.percent && parsed > 100) {
      return 'Maksimal 100%.';
    }
    return null;
  }

  String? _validateTax(String? value) {
    final String raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return null;
    }
    final double? parsed = _parseDecimal(raw);
    if (parsed == null || parsed < 0 || parsed > 100) {
      return 'Pajak harus 0–100%.';
    }
    return null;
  }

  String? _validateCash(String? value) {
    if (_paymentMethod != PosPaymentMethod.cash) {
      return null;
    }
    final String raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return null;
    }
    if (_cashReceived + 0.00001 < _cart.grandTotal) {
      return 'Uang diterima kurang dari total.';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorText = null);

    if (_cart.isEmpty) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_paymentMethod == PosPaymentMethod.cash &&
        _cashReceived + 0.00001 < _cart.grandTotal) {
      setState(() => _errorText = 'Uang diterima kurang dari grand total.');
      return;
    }

    setState(() => _submitting = true);

    try {
      final TransactionModel transaction = await context
          .read<AuthProvider>()
          .api
          .createTransaction(
            _cart.buildPayload(
              paymentMethod: _paymentMethod.apiValue,
              cashReceived: _paymentMethod == PosPaymentMethod.cash
                  ? _cashReceived
                  : 0,
            ),
          );

      if (!mounted) {
        return;
      }

      _cart.clear();
      unawaited(context.read<PosProvider>().refresh());
      unawaited(context.read<ProductProvider>().refresh());

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptScreen(transaction: transaction),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.statusCode == 409) {
        _applyStockConflict(e.data);
        unawaited(context.read<PosProvider>().refresh());
      }
      setState(() {
        _errorText = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = 'Gagal menyimpan transaksi. Silakan coba lagi.';
        _submitting = false;
      });
    }
  }

  void _applyStockConflict(dynamic data) {
    if (data is! Map) {
      return;
    }
    final int? variantId = (data['product_variant_id'] as num?)?.toInt();
    final int? availableStock = (data['available_stock'] as num?)?.toInt();
    if (variantId != null && availableStock != null) {
      _cart.applyStockConflict(variantId, availableStock);
      _showMessage(
        'Stok disesuaikan menjadi $availableStock. Periksa kembali keranjang.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final CartProvider cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: cart.isEmpty
          ? _buildEmptyState()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: <Widget>[
                  const _SectionLabel('Item Keranjang'),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < cart.items.length; i++) ...<Widget>[
                          _CartItemTile(
                            item: cart.items[i],
                            onIncrement: () {
                              if (!cart.increment(cart.items[i].variantId)) {
                                _showMessage('Jumlah sudah mencapai stok.');
                              }
                            },
                            onDecrement: () {
                              cart.decrement(cart.items[i].variantId);
                            },
                            onRemove: () {
                              cart.remove(cart.items[i].variantId);
                            },
                          ),
                          if (i != cart.items.length - 1)
                            const Divider(height: 1),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('Diskon'),
                  const SizedBox(height: 8),
                  _buildDiscountCard(cart),
                  const SizedBox(height: 18),
                  const _SectionLabel('Pajak / PPN'),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: TextFormField(
                        controller: _taxController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Persentase pajak',
                          prefixIcon: Icon(Icons.percent_rounded),
                          suffixText: '%',
                        ),
                        validator: _validateTax,
                        onChanged: (String value) {
                          _taxEdited = true;
                          if (value.trim().isEmpty) {
                            cart.setTaxPercent(0);
                            return;
                          }
                          final double? parsed = _parseDecimal(value);
                          if (parsed != null && parsed >= 0 && parsed <= 100) {
                            cart.setTaxPercent(parsed);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('Metode Pembayaran'),
                  const SizedBox(height: 8),
                  _buildPaymentMethods(),
                  if (_paymentMethod == PosPaymentMethod.cash) ...<Widget>[
                    const SizedBox(height: 12),
                    _buildCashCard(cart),
                  ],
                  if (_errorText != null) ...<Widget>[
                    const SizedBox(height: 16),
                    _ErrorBanner(message: _errorText!),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: cart.isEmpty ? null : _buildBottomBar(cart),
    );
  }

  Widget _buildDiscountCard(CartProvider cart) {
    final bool showInput = cart.discountType != CartDiscountType.none;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CartDiscountType.values
                  .map(
                    (CartDiscountType type) => ChoiceChip(
                      label: Text(type.label),
                      selected: cart.discountType == type,
                      showCheckmark: false,
                      onSelected: (_) => _changeDiscountType(type),
                      selectedColor: AppColors.primaryTint,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: cart.discountType == type
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: cart.discountType == type
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  )
                  .toList(),
            ),
            if (showInput) ...<Widget>[
              const SizedBox(height: 12),
              TextFormField(
                controller: _discountController,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  if (cart.discountType == CartDiscountType.nominal)
                    FilteringTextInputFormatter.digitsOnly
                  else
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: cart.discountType == CartDiscountType.nominal
                      ? 'Nominal diskon'
                      : 'Persen diskon',
                  prefixText: cart.discountType == CartDiscountType.nominal
                      ? 'Rp '
                      : null,
                  suffixText: cart.discountType == CartDiscountType.percent
                      ? '%'
                      : null,
                ),
                validator: _validateDiscount,
                onChanged: (String value) {
                  cart.setDiscountValue(_parseDecimal(value) ?? 0);
                },
              ),
            ],
            if (cart.discountAmount > 0) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  const Text(
                    'Potongan',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '-${CurrencyFormatter.format(cart.discountAmount)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethods() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PosPaymentMethod.values
                  .map(
                    (PosPaymentMethod method) => ChoiceChip(
                      avatar: Icon(
                        method.icon,
                        size: 16,
                        color: _paymentMethod == method
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      label: Text(method.label),
                      selected: _paymentMethod == method,
                      showCheckmark: false,
                      onSelected: (_) {
                        setState(() => _paymentMethod = method);
                      },
                      selectedColor: AppColors.primaryTint,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                        color: _paymentMethod == method
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _paymentMethod == method
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  )
                  .toList(),
            ),
            if (_paymentMethod != PosPaymentMethod.cash) ...<Widget>[
              const SizedBox(height: 10),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Pembayaran hanya dicatat sebagai lunas '
                      '(tanpa payment gateway).',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCashCard(CartProvider cart) {
    final bool hasCash = _cashController.text.trim().isNotEmpty;
    final bool sufficient = hasCash && _changeAmount >= -0.00001;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextFormField(
              controller: _cashController,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Uang Diterima',
                prefixText: 'Rp ',
              ),
              validator: _validateCash,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _QuickCashButton(
                  label: 'Uang Pas',
                  onPressed: () => _setCash(cart.grandTotal),
                ),
                _QuickCashButton(
                  label: 'Rp 20.000',
                  onPressed: () => _setCash(20000),
                ),
                _QuickCashButton(
                  label: 'Rp 50.000',
                  onPressed: () => _setCash(50000),
                ),
                _QuickCashButton(
                  label: 'Rp 100.000',
                  onPressed: () => _setCash(100000),
                ),
              ],
            ),
            if (hasCash) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: sufficient
                      ? AppColors.successBackground
                      : AppColors.errorBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      sufficient
                          ? Icons.check_circle_outline_rounded
                          : Icons.error_outline_rounded,
                      size: 18,
                      color: sufficient ? AppColors.success : AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sufficient
                            ? 'Kembalian ${CurrencyFormatter.format(_changeAmount)}'
                            : 'Kurang ${CurrencyFormatter.format(-_changeAmount)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: sufficient
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(CartProvider cart) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _SummaryRow(
                label: 'Subtotal',
                value: CurrencyFormatter.format(cart.subtotal),
              ),
              if (cart.discountAmount > 0)
                _SummaryRow(
                  label: 'Diskon',
                  value: '-${CurrencyFormatter.format(cart.discountAmount)}',
                  valueColor: AppColors.success,
                ),
              if (cart.taxAmount > 0)
                _SummaryRow(
                  label: 'Pajak (${_numberText(cart.taxPercent)}%)',
                  value: CurrencyFormatter.format(cart.taxAmount),
                ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Divider(height: 1),
              ),
              Row(
                children: <Widget>[
                  const Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    CurrencyFormatter.format(cart.grandTotal),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('Bayar & Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.shopping_cart_outlined,
                size: 34,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Keranjang kosong',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tambahkan produk terlebih dahulu dari katalog kasir.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Kembali ke Kasir'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({
    required this.item,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
  });

  final CartItem item;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  item.displayName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus item',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      CurrencyFormatter.format(item.sellPrice),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Stok: ${item.stock}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                CurrencyFormatter.format(item.lineSubtotal),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 10),
              _QtyStepper(
                qty: item.qty,
                canDecrement: item.qty > 1,
                canIncrement: item.qty < item.stock,
                onIncrement: onIncrement,
                onDecrement: onDecrement,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({
    required this.qty,
    required this.canDecrement,
    required this.canIncrement,
    required this.onIncrement,
    required this.onDecrement,
  });

  final int qty;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StepperButton(
            icon: Icons.remove_rounded,
            enabled: canDecrement,
            onPressed: onDecrement,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$qty',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          _StepperButton(
            icon: Icons.add_rounded,
            enabled: canIncrement,
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon, size: 16),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
      color: AppColors.textPrimary,
      disabledColor: AppColors.border,
    );
  }
}

class _QuickCashButton extends StatelessWidget {
  const _QuickCashButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ],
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

double? _parseDecimal(String value) {
  final String normalized = value.trim().replaceAll(',', '.');
  if (normalized.isEmpty) {
    return null;
  }
  return double.tryParse(normalized);
}

String _numberText(num value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toString();
}
