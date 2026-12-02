class MenuItemModel {
  final String id;
  final String shopId;
  final String categoryId;
  final String name;
  final String description;
  final double price;
  final String imageUrl;
  final String imageKey;
  final bool isAvailable;

  MenuItemModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    this.imageKey = '',
    required this.isAvailable,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'categoryId': categoryId,
      'name': name,
      'description': description,
      'price': price,
      'imageUrl': imageUrl,
      'imageKey': imageKey,
      'isAvailable': isAvailable,
    };
  }

  factory MenuItemModel.fromMap(Map<String, dynamic> map) {
    return MenuItemModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      categoryId: map['categoryId'] ?? '',
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      imageUrl: map['imageUrl'] ?? '',
      imageKey: map['imageKey'] ?? '',
      isAvailable: map['isAvailable'] ?? true,
    );
  }
}
