import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';
import '../../data/models/product_variant_model.dart';
import '../../providers/product_provider.dart';

/// Form tambah/edit produk beserta varian dan stok.
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});

  final ProductModel? product;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _singleCostController = TextEditingController();
  final TextEditingController _singleSellController = TextEditingController();
  final TextEditingController _singleStockController = TextEditingController();

  final List<_VariantDraft> _variants = <_VariantDraft>[];
  final List<_VariantDraft> _retiredDrafts = <_VariantDraft>[];
  final Set<int> _deletedVariantIds = <int>{};

  late int _categoryValue;
  bool _multiVariant = false;
  String? _errorText;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final ProductModel? product = widget.product;

    _nameController.text = product?.name ?? '';
    _descriptionController.text = product?.description ?? '';
    _categoryValue = product?.categoryId ?? 0;

    final List<ProductVariantModel> active =
        product?.activeVariants ?? const <ProductVariantModel>[];
    if (active.isEmpty) {
      _variants.add(_VariantDraft(variantName: 'Standar'));
    } else {
      _variants.addAll(active.map(_VariantDraft.fromVariant));
    }

    _multiVariant =
        active.length > 1 ||
        (active.length == 1 &&
            active.first.variantName.toLowerCase() != 'standar');

    if (!_multiVariant) {
      final _VariantDraft first = _variants.first;
      _singleCostController.text = first.costController.text;
      _singleSellController.text = first.sellController.text;
      _singleStockController.text = first.stockController.text;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final ProductProvider provider = context.read<ProductProvider>();
      if (provider.categories.isEmpty) {
        provider.loadCategories();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _singleCostController.dispose();
    _singleSellController.dispose();
    _singleStockController.dispose();
    for (final _VariantDraft draft in _variants) {
      draft.dispose();
    }
    for (final _VariantDraft draft in _retiredDrafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addVariant() {
    setState(() {
      _variants.add(_VariantDraft());
    });
  }

  void _removeVariant(int index) {
    if (_variants.length <= 1) {
      return;
    }
    setState(() {
      final _VariantDraft draft = _variants.removeAt(index);
      if (draft.id != null) {
        _deletedVariantIds.add(draft.id!);
      }
      _retiredDrafts.add(draft);
    });
  }

  void _syncFirstDraftFromSingle() {
    if (_variants.isEmpty) {
      _variants.add(_VariantDraft(variantName: 'Standar'));
    }
    final _VariantDraft first = _variants.first;
    if (first.nameController.text.trim().isEmpty) {
      first.nameController.text = 'Standar';
    }
    first.costController.text = _singleCostController.text;
    first.sellController.text = _singleSellController.text;
    first.stockController.text = _singleStockController.text;
  }

  void _copyFirstDraftToSingle() {
    if (_variants.isEmpty) {
      _variants.add(_VariantDraft(variantName: 'Standar'));
    }
    final _VariantDraft first = _variants.first;
    first.nameController.text = 'Standar';
    _singleCostController.text = first.costController.text;
    _singleSellController.text = first.sellController.text;
    _singleStockController.text = first.stockController.text;
  }

  Future<void> _onMultiVariantChanged(bool value) async {
    if (value == _multiVariant) {
      return;
    }

    if (value) {
      setState(() {
        _syncFirstDraftFromSingle();
        _multiVariant = true;
      });
      return;
    }

    if (_variants.length > 1) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('Matikan Varian Ganda'),
            content: const Text(
              'Hanya varian pertama yang akan disimpan sebagai varian '
              '"Standar". Varian lainnya akan dihapus.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Lanjutkan'),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) {
        return;
      }
    }

    setState(() {
      _copyFirstDraftToSingle();
      _multiVariant = false;
    });
  }

  String? _requiredValidator(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Wajib diisi';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorText = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_multiVariant && _variants.isEmpty) {
      setState(() => _errorText = 'Tambahkan minimal satu varian.');
      return;
    }

    final ProductProvider provider = context.read<ProductProvider>();
    final bool success = await provider.saveProduct(
      id: widget.product?.id,
      payload: _buildPayload(),
    );

    if (!mounted) {
      return;
    }

    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _errorText = provider.error ?? 'Gagal menyimpan produk.';
    });
  }

  Map<String, dynamic> _buildPayload() {
    final String name = _nameController.text.trim();
    final String description = _descriptionController.text.trim();
    final int? categoryId = _categoryValue == 0 ? null : _categoryValue;
    final List<Map<String, dynamic>> variants;
    final Set<int> deletedIds = <int>{..._deletedVariantIds};

    if (_multiVariant) {
      variants = _variants.map((_VariantDraft draft) {
        return <String, dynamic>{
          if (draft.id != null) 'id': draft.id,
          'variant_name': draft.nameController.text.trim().isEmpty
              ? 'Standar'
              : draft.nameController.text.trim(),
          'sku': draft.skuController.text.trim().isEmpty
              ? null
              : draft.skuController.text.trim(),
          'cost_price': CurrencyFormatter.parse(draft.costController.text),
          'sell_price': CurrencyFormatter.parse(draft.sellController.text),
          'stock': int.tryParse(draft.stockController.text.trim()) ?? 0,
        };
      }).toList();
    } else {
      final _VariantDraft first = _variants.isEmpty
          ? _VariantDraft(variantName: 'Standar')
          : _variants.first;
      variants = <Map<String, dynamic>>[
        <String, dynamic>{
          if (first.id != null) 'id': first.id,
          'variant_name': 'Standar',
          'sku': first.skuController.text.trim().isEmpty
              ? null
              : first.skuController.text.trim(),
          'cost_price': CurrencyFormatter.parse(_singleCostController.text),
          'sell_price': CurrencyFormatter.parse(_singleSellController.text),
          'stock': int.tryParse(_singleStockController.text.trim()) ?? 0,
        },
      ];
      for (final _VariantDraft draft in _variants.skip(1)) {
        if (draft.id != null) {
          deletedIds.add(draft.id!);
        }
      }
    }

    return <String, dynamic>{
      'name': name,
      'category_id': categoryId,
      'description': description.isEmpty ? null : description,
      'variants': variants,
      if (deletedIds.isNotEmpty) 'deleted_variant_ids': deletedIds.toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final ProductProvider provider = context.watch<ProductProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Produk' : 'Tambah Produk')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              const _SectionLabel('Informasi Produk'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 150,
                decoration: const InputDecoration(
                  labelText: 'Nama Produk',
                  hintText: 'mis. Kopi Kapal Api',
                ),
                validator: (String? value) {
                  final String text = (value ?? '').trim();
                  if (text.isEmpty) {
                    return 'Nama produk wajib diisi.';
                  }
                  if (text.length > 150) {
                    return 'Maksimal 150 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 4),
              _buildCategoryDropdown(provider),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (opsional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 18),
              Card(
                margin: EdgeInsets.zero,
                child: SwitchListTile(
                  value: _multiVariant,
                  onChanged: provider.saving ? null : _onMultiVariantChanged,
                  title: const Text(
                    'Produk memiliki beberapa varian',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Matikan jika produk hanya punya satu varian standar.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_multiVariant)
                _buildMultiVariantSection()
              else
                _buildSingleVariantSection(),
              if (_errorText != null) ...<Widget>[
                const SizedBox(height: 16),
                Container(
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
                          _errorText!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: provider.saving ? null : _save,
                  child: provider.saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Produk'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown(ProductProvider provider) {
    final Map<int, String> options = <int, String>{0: 'Tanpa kategori'};
    for (final CategoryModel category in provider.categories) {
      options[category.id] = category.name;
    }
    if (_categoryValue != 0 && !options.containsKey(_categoryValue)) {
      options[_categoryValue] = widget.product?.categoryName ?? 'Kategori';
    }

    return DropdownButtonFormField<int>(
      initialValue: _categoryValue,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Kategori',
        prefixIcon: Icon(Icons.category_outlined),
      ),
      items: options.entries
          .map(
            (MapEntry<int, String> entry) => DropdownMenuItem<int>(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: provider.saving
          ? null
          : (int? value) {
              setState(() => _categoryValue = value ?? 0);
            },
    );
  }

  Widget _buildSingleVariantSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionLabel('Detail Varian Standar'),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: _priceField(_singleCostController, 'Harga Modal'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _priceField(_singleSellController, 'Harga Jual'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _stockField(_singleStockController),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMultiVariantSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: _SectionLabel('Daftar Varian')),
            TextButton.icon(
              onPressed: _addVariant,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (int i = 0; i < _variants.length; i++) ...<Widget>[
          _buildVariantCard(i),
          if (i != _variants.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildVariantCard(int index) {
    final _VariantDraft draft = _variants[index];

    return Card(
      key: ObjectKey(draft),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Varian ${index + 1}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (_variants.length > 1)
                  IconButton(
                    tooltip: 'Hapus varian',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _removeVariant(index),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: draft.nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Varian',
                hintText: 'mis. Pedas',
              ),
              validator: _requiredValidator,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: draft.skuController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'SKU (opsional)'),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _priceField(draft.costController, 'Harga Modal'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _priceField(draft.sellController, 'Harga Jual'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _stockField(draft.stockController),
          ],
        ),
      ),
    );
  }

  Widget _priceField(TextEditingController controller, String label) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(labelText: label, prefixText: 'Rp '),
      validator: _requiredValidator,
    );
  }

  Widget _stockField(TextEditingController controller) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: const InputDecoration(labelText: 'Stok', suffixText: 'unit'),
      validator: _requiredValidator,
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

class _VariantDraft {
  _VariantDraft({
    this.id,
    String variantName = '',
    String? sku,
    String? costPrice,
    String? sellPrice,
    String? stock,
  }) : nameController = TextEditingController(text: variantName),
       skuController = TextEditingController(text: sku ?? ''),
       costController = TextEditingController(text: costPrice ?? ''),
       sellController = TextEditingController(text: sellPrice ?? ''),
       stockController = TextEditingController(text: stock ?? '');

  factory _VariantDraft.fromVariant(ProductVariantModel variant) {
    return _VariantDraft(
      id: variant.id,
      variantName: variant.variantName,
      sku: variant.sku,
      costPrice: _numberText(variant.costPrice),
      sellPrice: _numberText(variant.sellPrice),
      stock: _numberText(variant.stock),
    );
  }

  final int? id;
  final TextEditingController nameController;
  final TextEditingController skuController;
  final TextEditingController costController;
  final TextEditingController sellController;
  final TextEditingController stockController;

  void dispose() {
    nameController.dispose();
    skuController.dispose();
    costController.dispose();
    sellController.dispose();
    stockController.dispose();
  }
}

String _numberText(num value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toString();
}
