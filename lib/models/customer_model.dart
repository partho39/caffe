class CustomerModel {
  final String id;
  final String name;
  final int totalOrders;
  final double totalSpent;
  final int loyaltyPoints;

  CustomerModel({
    required this.id,
    required this.name,
    required this.totalOrders,
    required this.totalSpent,
    required this.loyaltyPoints,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'totalOrders': totalOrders,
      'totalSpent': totalSpent,
      'loyaltyPoints': loyaltyPoints,
    };
  }

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      totalOrders: map['totalOrders'] ?? 0,
      totalSpent: (map['totalSpent'] ?? 0.0).toDouble(),
      loyaltyPoints: map['loyaltyPoints'] ?? 0,
    );
  }
}
