import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../data/models/category_model.dart';
import '../../providers/product_provider.dart';

/// Tampilkan bottom sheet untuk mengelola kategori produk.
Future<void> showCategoryManagerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (BuildContext sheetContext) => const _CategoryManagerSheet(),
  );
}

class _CategoryManagerSheet extends StatelessWidget {
  const _CategoryManagerSheet();

  @override
  Widget build(BuildContext context) {
    final ProductProvider provider = context.watch<ProductProvider>();

    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.78,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Kelola Kategori',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openCategoryDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Kategori'),
                ),
              ),
            ),
            Expanded(child: _buildList(context, provider)),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, ProductProvider provider) {
    if (provider.loadingCategories && provider.categories.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.primary,
        ),
      );
    }

    if (provider.categories.isEmpty) {
      if (provider.error != null) {
        return _MessageState(
          icon: Icons.cloud_off_rounded,
          message: provider.error!,
          actionLabel: 'Coba lagi',
          onAction: () => context.read<ProductProvider>().loadCategories(),
        );
      }
      return const _MessageState(
        icon: Icons.category_outlined,
        message: 'Belum ada kategori.\nTambahkan kategori pertama Anda.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => context.read<ProductProvider>().loadCategories(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: provider.categories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) {
          final CategoryModel category = provider.categories[index];
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 2,
              ),
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.sell_outlined,
                  size: 19,
                  color: AppColors.primary,
                ),
              ),
              title: Text(
                category.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Text(
                '${category.productCount} produk',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: () =>
                        _openCategoryDialog(context, category: category),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Hapus',
                    onPressed: () => _confirmDeleteCategory(context, category),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> _openCategoryDialog(
  BuildContext context, {
  CategoryModel? category,
}) async {
  final TextEditingController controller = TextEditingController(
    text: category?.name ?? '',
  );
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final bool? submitted = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(category == null ? 'Tambah Kategori' : 'Edit Kategori'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 50,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama kategori',
              hintText: 'mis. Minuman',
            ),
            validator: (String? value) {
              final String text = (value ?? '').trim();
              if (text.isEmpty) {
                return 'Nama kategori wajib diisi.';
              }
              if (text.length > 50) {
                return 'Maksimal 50 karakter.';
              }
              return null;
            },
            onFieldSubmitted: (_) {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      );
    },
  );

  final String name = controller.text.trim();
  controller.dispose();

  if (submitted != true || !context.mounted || name.isEmpty) {
    return;
  }

  final ProductProvider provider = context.read<ProductProvider>();
  final bool success = category == null
      ? await provider.createCategory(name)
      : await provider.updateCategory(category.id, name);

  if (!context.mounted) {
    return;
  }
  _showSnack(
    context,
    success
        ? (category == null ? 'Kategori ditambahkan.' : 'Kategori diperbarui.')
        : provider.error ?? 'Gagal menyimpan kategori.',
  );
}

Future<void> _confirmDeleteCategory(
  BuildContext context,
  CategoryModel category,
) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Hapus Kategori'),
        content: Text(
          'Kategori "${category.name}" akan dihapus. '
          'Produk di dalamnya tetap ada tanpa kategori.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) {
    return;
  }

  final ProductProvider provider = context.read<ProductProvider>();
  final bool success = await provider.deleteCategory(category.id);

  if (!context.mounted) {
    return;
  }
  _showSnack(
    context,
    success
        ? 'Kategori dihapus.'
        : provider.error ?? 'Gagal menghapus kategori.',
  );
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
