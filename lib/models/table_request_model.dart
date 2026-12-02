class TableRequestModel {
  final String id;
  final String shopId;
  final int tableNumber;
  final String tableName;
  final String requestType; // 'call_waiter', 'water', 'request_bill'
  final String status; // 'pending', 'resolved'
  final DateTime createdAt;

  TableRequestModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.tableNumber,
    required this.tableName,
    required this.requestType,
    this.status = 'pending',
    required this.createdAt,
  });

  String get label {
    switch (requestType) {
      case 'water':
        return 'Water Requested';
      case 'request_bill':
        return 'Bill Requested';
      default:
        return 'Waiter Called';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'tableNumber': tableNumber,
      'tableName': tableName,
      'requestType': requestType,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory TableRequestModel.fromMap(Map<String, dynamic> map) {
    return TableRequestModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      tableNumber: map['tableNumber'] ?? 1,
      tableName: map['tableName'] ?? 'Table',
      requestType: map['requestType'] ?? 'call_waiter',
      status: map['status'] ?? 'pending',
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
    );
  }
}
