class OrderItemModel {
  final String menuItemId;
  final String name;
  final double price;
  final int quantity;
  final String? size; // 'Regular', 'Large'
  final String? sugarLevel; // 'Normal', 'Less Sugar', 'No Sugar'
  final String? temperature; // 'Hot', 'Iced'
  final String? note;

  OrderItemModel({
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.quantity,
    this.size,
    this.sugarLevel,
    this.temperature,
    this.note,
  });

  String get customizationSummary {
    final parts = <String>[];
    if (size != null && size!.isNotEmpty) parts.add(size!);
    if (temperature != null && temperature!.isNotEmpty) parts.add(temperature!);
    if (sugarLevel != null && sugarLevel!.isNotEmpty) parts.add(sugarLevel!);
    if (note != null && note!.isNotEmpty) parts.add('Note: $note');
    return parts.join(' • ');
  }

  Map<String, dynamic> toMap() {
    return {
      'menuItemId': menuItemId,
      'name': name,
      'price': price,
      'quantity': quantity,
      if (size != null) 'size': size,
      if (sugarLevel != null) 'sugarLevel': sugarLevel,
      if (temperature != null) 'temperature': temperature,
      if (note != null && note!.isNotEmpty) 'note': note,
    };
  }

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    return OrderItemModel(
      menuItemId: map['menuItemId'] ?? '',
      name: map['name'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      quantity: map['quantity'] ?? 1,
      size: map['size'],
      sugarLevel: map['sugarLevel'],
      temperature: map['temperature'],
      note: map['note'],
    );
  }
}

class OrderModel {
  final String id;
  final String shopId;
  final int tableNumber;
  final String customerName;
  final List<OrderItemModel> items;
  final double subtotalPrice;
  final double discountAmount;
  final String? promoCode;
  final double totalPrice;
  final String status; // 'pending', 'cooking', 'ready', 'delivered', 'completed', 'cancelled'
  final String paymentStatus; // 'cash_due', 'paid'
  final String paymentMethod; // 'cash', 'bkash', 'nagad', 'card'
  final String? orderNote;
  final DateTime createdAt;

  OrderModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.tableNumber,
    required this.customerName,
    required this.items,
    double? subtotalPrice,
    this.discountAmount = 0.0,
    this.promoCode,
    required this.totalPrice,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod = 'cash',
    this.orderNote,
    required this.createdAt,
  }) : subtotalPrice = subtotalPrice ?? totalPrice;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'tableNumber': tableNumber,
      'customerName': customerName,
      'items': items.map((x) => x.toMap()).toList(),
      'subtotalPrice': subtotalPrice,
      'discountAmount': discountAmount,
      if (promoCode != null && promoCode!.isNotEmpty) 'promoCode': promoCode,
      'totalPrice': totalPrice,
      'status': status,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      if (orderNote != null && orderNote!.isNotEmpty) 'orderNote': orderNote,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    final total = (map['totalPrice'] ?? 0.0).toDouble();
    return OrderModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      tableNumber: map['tableNumber'] ?? 1,
      customerName: map['customerName'] ?? '',
      items: (map['items'] as List<dynamic>?)
              ?.map((x) => OrderItemModel.fromMap(x))
              .toList() ??
          [],
      subtotalPrice: (map['subtotalPrice'] ?? total).toDouble(),
      discountAmount: (map['discountAmount'] ?? 0.0).toDouble(),
      promoCode: map['promoCode'],
      totalPrice: total,
      status: map['status'] ?? 'pending',
      paymentStatus: map['paymentStatus'] ?? 'cash_due',
      paymentMethod: map['paymentMethod'] ?? 'cash',
      orderNote: map['orderNote'],
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
    );
  }
}
