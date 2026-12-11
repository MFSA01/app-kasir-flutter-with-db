/// Model kategori produk.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.productCount = 0,
    this.createdAt,
  });

  final int id;
  final String name;
  final int productCount;
  final String? createdAt;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      productCount: (json['product_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'id': id, 'name': name};
  }
}
