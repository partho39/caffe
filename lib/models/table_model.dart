class TableModel {
  final String id;
  final String shopId;
  final int tableNumber;
  final String name;
  final String status; // 'available', 'occupied'
  final String? currentCustomerName;

  TableModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.tableNumber,
    required this.name,
    required this.status,
    this.currentCustomerName,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'tableNumber': tableNumber,
      'name': name,
      'status': status,
      'currentCustomerName': currentCustomerName,
    };
  }

  factory TableModel.fromMap(Map<String, dynamic> map) {
    return TableModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      tableNumber: map['tableNumber'] ?? 1,
      name: map['name'] ?? '',
      status: map['status'] ?? 'available',
      currentCustomerName: map['currentCustomerName'],
    );
  }
}
