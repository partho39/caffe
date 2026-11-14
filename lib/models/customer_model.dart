class CustomerModel {
  final String id;
  final String shopId;
  final String name;
  final String cardCode;
  final int totalOrders;
  final double totalSpent;
  final int loyaltyPoints;

  CustomerModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.name,
    required this.cardCode,
    required this.totalOrders,
    required this.totalSpent,
    required this.loyaltyPoints,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'cardCode': cardCode,
      'totalOrders': totalOrders,
      'totalSpent': totalSpent,
      'loyaltyPoints': loyaltyPoints,
    };
  }

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    String rawId = map['id'] ?? '000000';
    String safeId = rawId.length >= 6 ? rawId.substring(0, 6) : rawId.padRight(6, '0');
    String generatedCode = 'LC-${safeId.toUpperCase()}';
    return CustomerModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      name: map['name'] ?? '',
      cardCode: map['cardCode'] ?? generatedCode,
      totalOrders: map['totalOrders'] ?? 0,
      totalSpent: (map['totalSpent'] ?? 0.0).toDouble(),
      loyaltyPoints: map['loyaltyPoints'] ?? 0,
    );
  }
}
