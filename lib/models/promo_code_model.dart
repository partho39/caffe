class PromoCodeModel {
  final String id;
  final String shopId;
  final String code;
  final String discountType; // 'percentage' or 'fixed'
  final double discountValue; // e.g. 10.0 (%) or 50.0 (Tk)
  final bool isActive;

  PromoCodeModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.code,
    required this.discountType,
    required this.discountValue,
    required this.isActive,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'code': code.toUpperCase(),
      'discountType': discountType,
      'discountValue': discountValue,
      'isActive': isActive,
    };
  }

  factory PromoCodeModel.fromMap(Map<String, dynamic> map) {
    return PromoCodeModel(
      id: map['id'] ?? '',
      shopId: map['shopId'] ?? 'default_shop',
      code: (map['code'] ?? '').toUpperCase(),
      discountType: map['discountType'] ?? 'percentage',
      discountValue: (map['discountValue'] ?? 0.0).toDouble(),
      isActive: map['isActive'] ?? true,
    );
  }
}
