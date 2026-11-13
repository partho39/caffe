class CategoryModel {
  final String id;
  final String shopId;
  final String name;
  final String description;

  CategoryModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.name,
    required this.description,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'description': description,
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      name: map['name'] ?? '',
      description: map['description'] ?? '',
    );
  }
}
