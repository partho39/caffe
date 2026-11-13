class OrderItemModel {
  final String menuItemId;
  final String name;
  final double price;
  final int quantity;

  OrderItemModel({
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.quantity,
  });

  Map<String, dynamic> toMap() {
    return {
      'menuItemId': menuItemId,
      'name': name,
      'price': price,
      'quantity': quantity,
    };
  }

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    return OrderItemModel(
      menuItemId: map['menuItemId'] ?? '',
      name: map['name'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      quantity: map['quantity'] ?? 1,
    );
  }
}

class OrderModel {
  final String id;
  final String shopId;
  final int tableNumber;
  final String customerName;
  final List<OrderItemModel> items;
  final double totalPrice;
  final String status; // 'pending', 'cooking', 'ready', 'delivered', 'completed'
  final String paymentStatus; // 'cash_due', 'paid'
  final DateTime createdAt;

  OrderModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.tableNumber,
    required this.customerName,
    required this.items,
    required this.totalPrice,
    required this.status,
    required this.paymentStatus,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'tableNumber': tableNumber,
      'customerName': customerName,
      'items': items.map((x) => x.toMap()).toList(),
      'totalPrice': totalPrice,
      'status': status,
      'paymentStatus': paymentStatus,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    return OrderModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      tableNumber: map['tableNumber'] ?? 1,
      customerName: map['customerName'] ?? '',
      items: (map['items'] as List<dynamic>?)
              ?.map((x) => OrderItemModel.fromMap(x))
              .toList() ??
          [],
      totalPrice: (map['totalPrice'] ?? 0.0).toDouble(),
      status: map['status'] ?? 'pending',
      paymentStatus: map['paymentStatus'] ?? 'cash_due',
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
    );
  }
}
