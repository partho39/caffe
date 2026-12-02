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

  factory TableModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawId = (map['id'] ?? '').toString().trim();
    final resolvedId = rawId.isNotEmpty ? rawId : (docId ?? '').trim();
    final rawShopId = (map['shopId'] ?? '').toString().trim();
    final rawTableNumber = map['tableNumber'];
    final parsedNumber = rawTableNumber is num
        ? rawTableNumber.toInt()
        : (int.tryParse('${rawTableNumber ?? ''}') ?? 1);
    final rawName = (map['name'] ?? '').toString().trim();

    return TableModel(
      id: resolvedId,
      shopId: rawShopId.isNotEmpty ? rawShopId : 'default_shop',
      tableNumber: parsedNumber,
      name: rawName.isNotEmpty ? rawName : 'Table $parsedNumber',
      status: map['status'] == 'occupied' ? 'occupied' : 'available',
      currentCustomerName: map['currentCustomerName']?.toString(),
    );
  }
}
