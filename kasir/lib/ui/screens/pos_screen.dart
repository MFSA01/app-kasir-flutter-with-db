import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';
import '../../data/models/product_variant_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/pos_provider.dart';
import '../../providers/settings_provider.dart';
import '../widgets/variant_picker_sheet.dart';
import 'checkout_screen.dart';

/// Katalog kasir (POS) dengan pencarian, filter kategori, dan keranjang.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      context.read<CartProvider>().clear();

      final PosProvider pos = context.read<PosProvider>();
      pos.resetState();
      pos.refresh();

      final SettingsProvider settings = context.read<SettingsProvider>();
      settings.ensureLoaded().then((_) {
        if (!mounted) {
          return;
        }
        context.read<CartProvider>().applyDefaultTaxPercent(
          settings.defaultTaxPercent,
        );
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) {
        return;
      }
      context.read<PosProvider>().setSearch(value);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<PosProvider>().setSearch('');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleProductTap(ProductModel product) {
    final CartProvider cart = context.read<CartProvider>();
    final List<ProductVariantModel> variants = product.activeVariants;

    if (variants.isEmpty) {
      _showMessage('Produk belum memiliki varian aktif.');
      return;
    }

    if (variants.length > 1) {
      showVariantPickerSheet(context, product: product);
      return;
    }

    final ProductVariantModel variant = variants.first;
    final CartAddResult result = cart.addVariant(product, variant);
    if (result == CartAddResult.outOfStock) {
      _showMessage('Stok ${product.name} habis.');
    } else if (result == CartAddResult.exceedsStock) {
      final int inCart = cart.qtyForVariant(variant.id);
      final int remaining = variant.stock - inCart;
      _showMessage(
        remaining <= 0
            ? 'Jumlah di keranjang sudah mencapai stok.'
            : 'Stok tersisa $remaining.',
      );
    }
  }

  Future<void> _openCheckout() async {
    if (context.read<CartProvider>().isEmpty) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CheckoutScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PosProvider pos = context.watch<PosProvider>();
    final CartProvider cart = context.watch<CartProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasir'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Muat ulang produk',
            onPressed: () => context.read<PosProvider>().refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: _clearSearch,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ),
              ),
            ),
          ),
          _buildCategoryChips(pos),
          const SizedBox(height: 6),
          Expanded(child: _buildCatalog(pos)),
          if (cart.isNotEmpty) _CartBar(cart: cart, onTap: _openCheckout),
        ],
      ),
    );
  }

  Widget _buildCategoryChips(PosProvider pos) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: pos.categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final CategoryModel? category = index == 0
              ? null
              : pos.categories[index - 1];
          final bool selected = pos.selectedCategoryId == category?.id;

          return ChoiceChip(
            label: Text(category?.name ?? 'Semua'),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) =>
                context.read<PosProvider>().selectCategory(category?.id),
            selectedColor: AppColors.primaryTint,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          );
        },
      ),
    );
  }

  Widget _buildCatalog(PosProvider pos) {
    if (pos.loadingProducts && pos.products.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.primary,
        ),
      );
    }

    if (pos.products.isEmpty && pos.error != null) {
      return _PosMessageState(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        iconBackground: AppColors.errorBackground,
        title: 'Gagal memuat produk',
        message: pos.error!,
        actionLabel: 'Coba Lagi',
        onAction: () => context.read<PosProvider>().refresh(),
      );
    }

    if (pos.products.isEmpty) {
      return _PosMessageState(
        icon: Icons.inventory_2_outlined,
        iconColor: AppColors.primary,
        iconBackground: AppColors.primaryTint,
        title: pos.hasActiveFilter
            ? 'Produk tidak ditemukan'
            : 'Belum ada produk',
        message: pos.hasActiveFilter
            ? 'Coba ubah kata kunci atau filter kategori.'
            : 'Tambahkan produk terlebih dahulu di tab Produk.',
        actionLabel: pos.hasActiveFilter ? 'Reset Filter' : 'Muat Ulang',
        onAction: pos.hasActiveFilter
            ? () => context.read<PosProvider>().clearFilters()
            : () => context.read<PosProvider>().refresh(),
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final int columns = width >= 1000
            ? 5
            : width >= 760
            ? 4
            : width >= 520
            ? 3
            : 2;

        return Stack(
          children: <Widget>[
            GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              physics: const AlwaysScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 158,
              ),
              itemCount: pos.products.length,
              itemBuilder: (BuildContext context, int index) {
                final ProductModel product = pos.products[index];
                return _PosProductCard(
                  product: product,
                  onTap: () => _handleProductTap(product),
                );
              },
            ),
            if (pos.loadingProducts)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: AppColors.transparent,
                  color: AppColors.primary,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PosProductCard extends StatelessWidget {
  const _PosProductCard({required this.product, required this.onTap});

  final ProductModel product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool available = product.totalStock > 0;
    final bool outOfStock = product.totalStock <= 0;
    final bool lowStock = !outOfStock && product.hasLowStock;

    final Color stockColor = outOfStock
        ? AppColors.error
        : lowStock
        ? AppColors.warning
        : AppColors.textSecondary;
    final String stockLabel = outOfStock
        ? 'Stok habis'
        : lowStock
        ? 'Stok menipis • ${product.totalStock}'
        : 'Stok ${product.totalStock}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: available ? onTap : null,
        child: Opacity(
          opacity: available ? 1 : 0.62,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  product.categoryName ?? 'Tanpa kategori',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  product.priceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  stockLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: lowStock || outOfStock ? FontWeight.w600 : null,
                    color: stockColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.cart, required this.onTap});

  final CartProvider cart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${cart.itemCount} item',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        CurrencyFormatter.format(cart.grandTotal),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: onTap,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: const Text('Checkout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PosMessageState extends StatelessWidget {
  const _PosMessageState({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 32, color: iconColor),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
