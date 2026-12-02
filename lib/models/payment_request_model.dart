class PaymentRequestModel {
  final String id;
  final String uid;
  final String shopId;
  final String userEmail;
  final String userName;
  final String planId; // 'monthly', 'yearly', 'lifetime'
  final int amount;
  final String senderPhone;
  final String trxId;
  final String status; // 'pending', 'approved', 'rejected'
  final String? rejectReason;
  final String? promoId;
  final String? promoCode;
  final int? discountAmount;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  const PaymentRequestModel({
    required this.id,
    required this.uid,
    required this.shopId,
    required this.userEmail,
    required this.userName,
    required this.planId,
    required this.amount,
    required this.senderPhone,
    required this.trxId,
    required this.status,
    this.rejectReason,
    this.promoId,
    this.promoCode,
    this.discountAmount,
    required this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'uid': uid,
      'shopId': shopId,
      'userEmail': userEmail,
      'userName': userName,
      'planId': planId,
      'amount': amount,
      'senderPhone': senderPhone,
      'trxId': trxId,
      'status': status,
      if (rejectReason != null) 'rejectReason': rejectReason,
      if (promoId != null) 'promoId': promoId,
      if (promoCode != null) 'promoCode': promoCode,
      if (discountAmount != null) 'discountAmount': discountAmount,
      'createdAt': createdAt.toIso8601String(),
      if (reviewedAt != null) 'reviewedAt': reviewedAt!.toIso8601String(),
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
    };
  }

  factory PaymentRequestModel.fromMap(Map<String, dynamic> map) {
    return PaymentRequestModel(
      id: (map['id'] as String?) ?? '',
      uid: (map['uid'] as String?) ?? '',
      shopId: (map['shopId'] as String?) ?? '',
      userEmail: (map['userEmail'] as String?) ?? '',
      userName: (map['userName'] as String?) ?? '',
      planId: (map['planId'] as String?) ?? 'monthly',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      senderPhone: (map['senderPhone'] as String?) ?? '',
      trxId: (map['trxId'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'pending',
      rejectReason: map['rejectReason'] as String?,
      promoId: map['promoId'] as String?,
      promoCode: map['promoCode'] as String?,
      discountAmount: (map['discountAmount'] as num?)?.toInt(),
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ?? DateTime.now(),
      reviewedAt: map['reviewedAt'] != null
          ? DateTime.tryParse(map['reviewedAt'].toString())
          : null,
      reviewedBy: map['reviewedBy'] as String?,
    );
  }
}
