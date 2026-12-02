import '../core/config/subscription_config.dart';

class SubscriptionModel {
  final String planId; // 'free', 'monthly', 'yearly', 'lifetime'
  final String status; // 'free', 'active', 'expired'
  final DateTime? startedAt;
  final DateTime? expiresAt; // null for free or lifetime
  final String? lastRequestId;

  const SubscriptionModel({
    required this.planId,
    required this.status,
    this.startedAt,
    this.expiresAt,
    this.lastRequestId,
  });

  factory SubscriptionModel.free() {
    return const SubscriptionModel(
      planId: 'free',
      status: 'free',
    );
  }

  bool get isLifetime => planId == 'lifetime' && status == 'active';

  bool get isPremium {
    if (status != 'active') return false;
    if (planId == 'lifetime') return true;
    if (planId == 'monthly' || planId == 'yearly') {
      if (expiresAt == null) return false;
      return DateTime.now().isBefore(expiresAt!);
    }
    return false;
  }

  bool get isExpired {
    if (planId == 'free' || planId == 'lifetime') return false;
    if (expiresAt == null) return false;
    return !DateTime.now().isBefore(expiresAt!);
  }

  int get daysRemaining {
    if (isLifetime || expiresAt == null) return 0;
    final diff = expiresAt!.difference(DateTime.now());
    if (diff.isNegative) return 0;
    return diff.inDays + (diff.inHours % 24 > 0 ? 1 : 0);
  }

  bool get isExpiringSoon {
    if (!isPremium || isLifetime || expiresAt == null) return false;
    return daysRemaining <= SubscriptionConfig.renewalReminderDays;
  }

  Map<String, dynamic> toMap() {
    return {
      'planId': planId,
      'status': status,
      'startedAt': startedAt?.toIso8601String(),
      'expiresAt': expiresAt?.toIso8601String(),
      'lastRequestId': lastRequestId,
    };
  }

  factory SubscriptionModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return SubscriptionModel.free();
    return SubscriptionModel(
      planId: (map['planId'] as String?) ?? 'free',
      status: (map['status'] as String?) ?? 'free',
      startedAt: _parseDate(map['startedAt']),
      expiresAt: _parseDate(map['expiresAt']),
      lastRequestId: map['lastRequestId'] as String?,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    try {
      final dynamic result = (value as dynamic).toDate();
      if (result is DateTime) return result;
    } catch (_) {}
    return null;
  }
}
