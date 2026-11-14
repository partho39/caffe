class InventoryItemModel {
  final String id;
  final String shopId;
  final String itemName;
  final double quantity;
  final String unit; // 'kg', 'liters', 'pcs', etc.
  final double minStockAlert;

  InventoryItemModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.minStockAlert,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'itemName': itemName,
      'quantity': quantity,
      'unit': unit,
      'minStockAlert': minStockAlert,
    };
  }

  factory InventoryItemModel.fromMap(Map<String, dynamic> map) {
    return InventoryItemModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      itemName: map['itemName'] ?? '',
      quantity: (map['quantity'] ?? 0.0).toDouble(),
      unit: map['unit'] ?? 'pcs',
      minStockAlert: (map['minStockAlert'] ?? 5.0).toDouble(),
    );
  }
}
