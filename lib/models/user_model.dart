import 'subscription_model.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String role; // 'admin', 'staff', 'kitchen', 'super_admin'
  final DateTime createdAt;
  final SubscriptionModel subscription;
  final bool welcomePromoEligible;
  final bool welcomePromoUsed;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
    required this.createdAt,
    SubscriptionModel? subscription,
    this.welcomePromoEligible = false,
    this.welcomePromoUsed = false,
  }) : subscription = subscription ?? SubscriptionModel.free();

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'role': role,
      'createdAt': createdAt.toIso8601String(),
      'subscription': subscription.toMap(),
      'welcomePromoEligible': welcomePromoEligible,
      'welcomePromoUsed': welcomePromoUsed,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      role: map['role'] ?? 'staff',
      createdAt: map['createdAt'] != null
          ? (DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
      subscription: SubscriptionModel.fromMap(
        map['subscription'] is Map<String, dynamic>
            ? map['subscription'] as Map<String, dynamic>
            : null,
      ),
      welcomePromoEligible: map['welcomePromoEligible'] == true,
      welcomePromoUsed: map['welcomePromoUsed'] == true,
    );
  }
}
