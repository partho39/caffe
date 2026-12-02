import 'package:cloud_firestore/cloud_firestore.dart';

class DashboardStats {
  final int totalUsers;
  final int freeUsers;
  final int monthlyActiveUsers;
  final int yearlyActiveUsers;
  final int lifetimeUsers;
  final int blockedUsers;
  final int pendingPayments;
  final int openTickets;
  final int activePromoCodes;
  final double totalRevenue;
  final double monthlyRevenue;
  final int totalApprovedPayments;

  const DashboardStats({
    required this.totalUsers,
    required this.freeUsers,
    required this.monthlyActiveUsers,
    required this.yearlyActiveUsers,
    required this.lifetimeUsers,
    required this.blockedUsers,
    required this.pendingPayments,
    required this.openTickets,
    required this.activePromoCodes,
    required this.totalRevenue,
    required this.monthlyRevenue,
    required this.totalApprovedPayments,
  });
}

class CafeUserModel {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String plan;
  final DateTime? planExpiresAt;
  final bool blocked;
  final DateTime? createdAt;

  const CafeUserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.plan,
    this.planExpiresAt,
    required this.blocked,
    this.createdAt,
  });

  bool get isSuperAdmin => role == 'super_admin';

  bool get isProActive {
    if (plan == 'lifetime') return true;
    if (plan == 'monthly' || plan == 'yearly') {
      return planExpiresAt != null && planExpiresAt!.isAfter(DateTime.now());
    }
    return false;
  }

  factory CafeUserModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final sub = data['subscription'] is Map<String, dynamic>
        ? data['subscription'] as Map<String, dynamic>
        : null;

    String plan = 'free';
    DateTime? expiresAt;
    if (sub != null) {
      final subStatus = (sub['status'] ?? 'free').toString();
      final subPlanId = (sub['planId'] ?? 'free').toString();
      final isLifetime = sub['isLifetime'] == true;
      if (isLifetime || subPlanId == 'lifetime') {
        plan = 'lifetime';
      } else if (subStatus == 'active' && subPlanId != 'free') {
        plan = subPlanId;
        expiresAt = _toDateTime(sub['expiresAt']);
      }
    } else if (data['plan'] != null) {
      plan = data['plan'].toString();
      expiresAt = _toDateTime(data['planExpiresAt']);
    }

    return CafeUserModel(
      uid: doc.id,
      name: (data['name'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      role: (data['role'] ?? 'admin').toString(),
      plan: plan,
      planExpiresAt: expiresAt,
      blocked: data['blocked'] == true,
      createdAt: _toDateTime(data['createdAt']),
    );
  }
}

class CafePaymentModel {
  final String requestId;
  final String trxId;
  final String uid;
  final String shopId;
  final String plan;
  final num amount;
  final String method;
  final String senderNumber;
  final String status;
  final DateTime? createdAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? rejectReason;
  final String? promoCode;
  final num? discountAmount;

  final String? userName;
  final String? userEmail;

  const CafePaymentModel({
    required this.requestId,
    required this.trxId,
    required this.uid,
    required this.shopId,
    required this.plan,
    required this.amount,
    required this.method,
    required this.senderNumber,
    required this.status,
    this.createdAt,
    this.reviewedBy,
    this.reviewedAt,
    this.rejectReason,
    this.promoCode,
    this.discountAmount,
    this.userName,
    this.userEmail,
  });

  bool get isPending => status == 'pending';

  factory CafePaymentModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    CafeUserModel? user,
  }) {
    final data = doc.data() ?? {};
    return CafePaymentModel(
      requestId: doc.id,
      trxId: (data['trxId'] ?? doc.id).toString(),
      uid: (data['uid'] ?? '').toString(),
      shopId: (data['shopId'] ?? data['uid'] ?? '').toString(),
      plan: (data['planId'] ?? data['plan'] ?? 'monthly').toString(),
      amount: (data['amount'] is num) ? data['amount'] as num : 0,
      method: (data['method'] ?? 'bKash').toString(),
      senderNumber: (data['senderPhone'] ?? data['senderNumber'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      createdAt: _toDateTime(data['createdAt']),
      reviewedBy: data['reviewedBy']?.toString(),
      reviewedAt: _toDateTime(data['reviewedAt']),
      rejectReason: data['rejectReason']?.toString(),
      promoCode: data['promoCode']?.toString(),
      discountAmount:
          (data['discountAmount'] is num) ? data['discountAmount'] as num : null,
      userName: (data['userName']?.toString().isNotEmpty ?? false)
          ? data['userName'].toString()
          : user?.name,
      userEmail: (data['userEmail']?.toString().isNotEmpty ?? false)
          ? data['userEmail'].toString()
          : user?.email,
    );
  }
}

class CafeTicketModel {
  final String id;
  final String uid;
  final String userEmail;
  final String userName;
  final String subject;
  final String status;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;

  const CafeTicketModel({
    required this.id,
    required this.uid,
    this.userEmail = '',
    this.userName = '',
    required this.subject,
    required this.status,
    this.lastMessage = '',
    this.lastMessageAt,
    this.createdAt,
  });

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';

  factory CafeTicketModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return CafeTicketModel(
      id: doc.id,
      uid: (data['uid'] ?? '').toString(),
      userEmail: (data['userEmail'] ?? '').toString(),
      userName: (data['userName'] ?? '').toString(),
      subject: (data['subject'] ?? '').toString(),
      status: (data['status'] ?? 'open').toString().trim().toLowerCase(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastMessageAt: _toDateTime(data['lastMessageAt']),
      createdAt: _toDateTime(data['createdAt']),
    );
  }
}

class CafeTicketMessageModel {
  final String id;
  final String senderId;
  final String senderRole;
  final String text;
  final DateTime? createdAt;

  const CafeTicketMessageModel({
    required this.id,
    required this.senderId,
    required this.senderRole,
    required this.text,
    this.createdAt,
  });

  bool get isAdmin {
    final role = senderRole.trim().toLowerCase();
    return role == 'admin' || role == 'super_admin';
  }

  factory CafeTicketMessageModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return CafeTicketMessageModel(
      id: doc.id,
      senderId: (data['senderId'] ?? '').toString(),
      senderRole: (data['senderRole'] ?? 'user').toString(),
      text: (data['text'] ?? '').toString(),
      createdAt: _toDateTime(data['createdAt']),
    );
  }
}

class SubscriptionPromoModel {
  final String id;
  final String code;
  final String discountType; // 'percentage' | 'fixed'
  final double discountValue;
  final String applicablePlan; // 'all' | 'monthly' | 'yearly' | 'lifetime'
  final int? maxUses;
  final int usedCount;
  final DateTime? expiresAt;
  final bool isActive;
  final DateTime? createdAt;

  const SubscriptionPromoModel({
    required this.id,
    required this.code,
    required this.discountType,
    required this.discountValue,
    this.applicablePlan = 'all',
    this.maxUses,
    this.usedCount = 0,
    this.expiresAt,
    required this.isActive,
    this.createdAt,
  });

  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);
  bool get isUsageExhausted => maxUses != null && usedCount >= maxUses!;
  bool get isUsable => isActive && !isExpired && !isUsageExhausted;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'code': code.trim().toUpperCase(),
      'discountType': discountType,
      'discountValue': discountValue,
      'applicablePlan': applicablePlan,
      if (maxUses != null) 'maxUses': maxUses,
      'usedCount': usedCount,
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
      'isActive': isActive,
      'createdAt': (createdAt ?? DateTime.now()).toIso8601String(),
    };
  }

  factory SubscriptionPromoModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return SubscriptionPromoModel(
      id: doc.id,
      code: (data['code'] ?? '').toString().toUpperCase(),
      discountType: (data['discountType'] ?? 'percentage').toString(),
      discountValue: (data['discountValue'] is num)
          ? (data['discountValue'] as num).toDouble()
          : 0.0,
      applicablePlan: (data['applicablePlan'] ?? 'all').toString(),
      maxUses: (data['maxUses'] is num) ? (data['maxUses'] as num).toInt() : null,
      usedCount:
          (data['usedCount'] is num) ? (data['usedCount'] as num).toInt() : 0,
      expiresAt: _toDateTime(data['expiresAt']),
      isActive: data['isActive'] != false,
      createdAt: _toDateTime(data['createdAt']),
    );
  }
}

class NewUserPromoConfigModel {
  final bool enabled;
  final String code;
  final int durationDays;
  final int totalRedemptions;
  final DateTime? updatedAt;
  final String? updatedBy;

  const NewUserPromoConfigModel({
    this.enabled = true,
    this.code = 'CAFE100',
    this.durationDays = 30,
    this.totalRedemptions = 0,
    this.updatedAt,
    this.updatedBy,
  });

  factory NewUserPromoConfigModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    int totalRedemptions = 0,
  }) {
    final data = doc.data();
    if (!doc.exists || data == null) {
      return NewUserPromoConfigModel(
        enabled: true,
        code: 'CAFE100',
        durationDays: 30,
        totalRedemptions: totalRedemptions,
      );
    }
    return NewUserPromoConfigModel(
      enabled: data['enabled'] != false,
      code: (data['code'] ?? 'CAFE100').toString().trim().toUpperCase(),
      durationDays:
          (data['durationDays'] is num) ? (data['durationDays'] as num).toInt() : 30,
      totalRedemptions: totalRedemptions,
      updatedAt: _toDateTime(data['updatedAt']),
      updatedBy: data['updatedBy']?.toString(),
    );
  }
}

class AdminNotificationModel {
  final String id;
  final String title;
  final String message;
  final String type; // 'promo' | 'announcement' | 'update'
  final String? promoCode;
  final String targetAudience; // 'all' | 'free' | 'pro'
  final bool isActive;
  final int pushCount;
  final DateTime? createdAt;
  final DateTime? pushedAt;
  final String? createdBy;

  const AdminNotificationModel({
    required this.id,
    required this.title,
    required this.message,
    this.type = 'promo',
    this.promoCode,
    this.targetAudience = 'all',
    this.isActive = true,
    this.pushCount = 1,
    this.createdAt,
    this.pushedAt,
    this.createdBy,
  });

  String get deliveryToken =>
      '${id}_${pushCount}_${pushedAt?.millisecondsSinceEpoch ?? createdAt?.millisecondsSinceEpoch ?? 0}';

  bool matchesUser({required bool isProActive}) {
    if (!isActive) return false;
    switch (targetAudience) {
      case 'free':
        return !isProActive;
      case 'pro':
        return isProActive;
      default:
        return true;
    }
  }

  Map<String, dynamic> toCreateMap({required String adminEmail}) {
    final cleanPromo = promoCode?.trim().toUpperCase();
    return {
      'id': id,
      'title': title.trim(),
      'message': message.trim(),
      'type': type,
      if (cleanPromo != null && cleanPromo.isNotEmpty) 'promoCode': cleanPromo,
      'targetAudience': targetAudience,
      'isActive': isActive,
      'pushCount': pushCount,
      'createdAt': FieldValue.serverTimestamp(),
      'pushedAt': FieldValue.serverTimestamp(),
      'createdBy': adminEmail,
    };
  }

  factory AdminNotificationModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final rawPromo = data['promoCode']?.toString().trim();
    return AdminNotificationModel(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      message: (data['message'] ?? '').toString(),
      type: (data['type'] ?? 'promo').toString(),
      promoCode: (rawPromo != null && rawPromo.isNotEmpty)
          ? rawPromo.toUpperCase()
          : null,
      targetAudience: (data['targetAudience'] ?? 'all').toString(),
      isActive: data['isActive'] != false,
      pushCount:
          (data['pushCount'] is num) ? (data['pushCount'] as num).toInt() : 1,
      createdAt: _toDateTime(data['createdAt']),
      pushedAt: _toDateTime(data['pushedAt']),
      createdBy: data['createdBy']?.toString(),
    );
  }
}

DateTime? _toDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
