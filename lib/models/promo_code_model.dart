class PromoCodeModel {
  final String id;
  final String shopId;
  final String code;
  final String discountType; // 'percentage' or 'fixed'
  final double discountValue; // e.g. 10.0 (%) or 50.0 (Tk)
  final double minOrderAmount;
  final int? maxUses;
  final int usedCount;
  final DateTime? expiresAt;
  final bool isActive;

  PromoCodeModel({
    required this.id,
    this.shopId = 'default_shop',
    required this.code,
    required this.discountType,
    required this.discountValue,
    this.minOrderAmount = 0.0,
    this.maxUses,
    this.usedCount = 0,
    this.expiresAt,
    required this.isActive,
  });

  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);
  bool get isUsageExhausted => maxUses != null && usedCount >= maxUses!;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'code': code.toUpperCase(),
      'discountType': discountType,
      'discountValue': discountValue,
      'minOrderAmount': minOrderAmount,
      if (maxUses != null) 'maxUses': maxUses,
      'usedCount': usedCount,
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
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
      minOrderAmount: (map['minOrderAmount'] ?? 0.0).toDouble(),
      maxUses: map['maxUses'],
      usedCount: map['usedCount'] ?? 0,
      expiresAt: map['expiresAt'] != null ? DateTime.tryParse(map['expiresAt']) : null,
      isActive: map['isActive'] ?? true,
    );
  }
}
