import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coffeeshop/core/config/subscription_config.dart';
import 'package:coffeeshop/features/admin/models/admin_models.dart';
import 'package:coffeeshop/models/subscription_model.dart';
import 'package:coffeeshop/models/user_model.dart';
import 'package:coffeeshop/services/billing/billing_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('New-user CAFE100 welcome promo models', () {
    test('SubscriptionConfig defines CAFE100 for 30 days', () {
      expect(SubscriptionConfig.newUserPromoCode, 'CAFE100');
      expect(SubscriptionConfig.newUserPromoDurationDays, 30);
    });

    test('UserModel serializes and deserializes welcome promo eligibility flags', () {
      final user = UserModel(
        uid: 'u1',
        email: 'new@cafe.com',
        name: 'New Owner',
        role: 'admin',
        createdAt: DateTime(2026, 12, 2),
        welcomePromoEligible: true,
        welcomePromoUsed: false,
      );

      final map = user.toMap();
      expect(map['welcomePromoEligible'], isTrue);
      expect(map['welcomePromoUsed'], isFalse);

      final parsed = UserModel.fromMap(map);
      expect(parsed.welcomePromoEligible, isTrue);
      expect(parsed.welcomePromoUsed, isFalse);

      final legacy = UserModel.fromMap({
        'uid': 'u0',
        'email': 'old@cafe.com',
        'name': 'Old Owner',
        'role': 'admin',
      });
      expect(legacy.welcomePromoEligible, isFalse);
      expect(legacy.welcomePromoUsed, isFalse);
    });

    test('SubscriptionModel and isShopDataPremium support Timestamp and ISO strings', () {
      final future = DateTime.now().add(const Duration(days: 20));
      final past = DateTime.now().subtract(const Duration(days: 2));

      final subFromTimestamp = SubscriptionModel.fromMap({
        'planId': 'monthly',
        'status': 'active',
        'expiresAt': Timestamp.fromDate(future),
      });
      expect(subFromTimestamp.isPremium, isTrue);

      expect(
        BillingService.isShopDataPremium({
          'isPremium': true,
          'premiumPlanId': 'monthly',
          'premiumExpiresAt': Timestamp.fromDate(future),
        }),
        isTrue,
      );

      expect(
        BillingService.isShopDataPremium({
          'isPremium': true,
          'premiumPlanId': 'monthly',
          'premiumExpiresAt': Timestamp.fromDate(past),
        }),
        isFalse,
      );
    });
  });

  group('AdminNotificationModel audience & delivery token', () {
    test('matchesUser filters by targetAudience and isActive', () {
      const allNotif = AdminNotificationModel(
        id: 'n1',
        title: 'All Promo',
        message: 'Use CAFE100',
        promoCode: 'CAFE100',
        targetAudience: 'all',
        isActive: true,
      );
      const freeOnly = AdminNotificationModel(
        id: 'n2',
        title: 'Upgrade',
        message: 'Go Pro',
        targetAudience: 'free',
        isActive: true,
      );
      const proOnly = AdminNotificationModel(
        id: 'n3',
        title: 'VIP',
        message: 'Thanks',
        targetAudience: 'pro',
        isActive: true,
      );
      const inactive = AdminNotificationModel(
        id: 'n4',
        title: 'Hidden',
        message: 'Old',
        targetAudience: 'all',
        isActive: false,
      );

      expect(allNotif.matchesUser(isProActive: false), isTrue);
      expect(allNotif.matchesUser(isProActive: true), isTrue);
      expect(freeOnly.matchesUser(isProActive: false), isTrue);
      expect(freeOnly.matchesUser(isProActive: true), isFalse);
      expect(proOnly.matchesUser(isProActive: false), isFalse);
      expect(proOnly.matchesUser(isProActive: true), isTrue);
      expect(inactive.matchesUser(isProActive: false), isFalse);
    });

    test('deliveryToken changes when pushCount increments on re-push', () {
      final firstPush = AdminNotificationModel(
        id: 'n1',
        title: 'Promo',
        message: 'Msg',
        pushCount: 1,
        pushedAt: DateTime(2026, 12, 2, 7, 0),
      );
      final repush = AdminNotificationModel(
        id: 'n1',
        title: 'Promo',
        message: 'Msg',
        pushCount: 2,
        pushedAt: DateTime(2026, 12, 2, 8, 0),
      );
      expect(firstPush.deliveryToken, isNot(repush.deliveryToken));
    });
  });
}
