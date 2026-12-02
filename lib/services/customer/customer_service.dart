import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/customer_model.dart';
import '../settings/shop_settings_service.dart';

class CustomerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Stream<List<CustomerModel>> getCustomers() {
    String shop = _shopId;
    return _firestore
        .collection('customers')
        .snapshots()
        .map((snapshot) {
      final customers = snapshot.docs
          .map((doc) => CustomerModel.fromMap(doc.data()))
          .where((c) {
            if (shop == 'default_shop') {
              return c.shopId == shop || c.shopId == 'default_shop' || c.shopId.isEmpty;
            } else {
              return c.shopId == shop;
            }
          })
          .toList();
      customers.sort((a, b) => b.loyaltyPoints.compareTo(a.loyaltyPoints));
      return customers;
    });
  }

  Future<void> deleteCustomer(String customerId) async {
    await _firestore.collection('customers').doc(customerId).delete();
  }

  Future<void> setCustomerRoyalStatus(String customerId, bool isRoyal) async {
    await _firestore.collection('customers').doc(customerId).update({
      'isRoyal': isRoyal,
    });
  }

  // Update or add customer loyalty points when an order is completed or a Royal card is generated
  static Future<void> updateCustomerLoyalty(
    String shopId,
    String customerName,
    double orderAmount, {
    bool forceRoyal = false,
  }) async {
    final trimmedName = customerName.trim();
    if (trimmedName.isEmpty) return;

    final firestore = FirebaseFirestore.instance;
    final normalizedName = trimmedName.toLowerCase();

    // Match within the same shop case-insensitively to prevent duplicates like "hi" and "Hi"
    final shopSnapshot = await firestore
        .collection('customers')
        .where('shopId', isEqualTo: shopId)
        .get();

    QueryDocumentSnapshot<Map<String, dynamic>>? existingDoc;
    for (final doc in shopSnapshot.docs) {
      final docName = (doc.data()['name'] as String? ?? '').trim().toLowerCase();
      if (docName == normalizedName) {
        existingDoc = doc;
        break;
      }
    }

    final royalSettings = await ShopSettingsService.getRoyalSettings(shopId: shopId);
    final int pointsEarned = (orderAmount / 100).floor(); // 1 point per ৳100 spent

    if (existingDoc == null) {
      final int initialOrders = forceRoyal && orderAmount == 0 ? 0 : 1;
      final bool autoRoyal = royalSettings.autoRoyalEnabled &&
          (initialOrders >= royalSettings.minOrdersForRoyal ||
              orderAmount >= royalSettings.minSpentForRoyal);
      final bool isRoyal = forceRoyal || autoRoyal;

      String id = firestore.collection('customers').doc().id;
      String safeId = id.length >= 6 ? id.substring(0, 6) : id.padRight(6, '0');
      String cardCode = 'LC-${safeId.toUpperCase()}';
      CustomerModel newCustomer = CustomerModel(
        id: id,
        shopId: shopId,
        name: trimmedName,
        cardCode: cardCode,
        totalOrders: initialOrders,
        totalSpent: orderAmount,
        loyaltyPoints: pointsEarned,
        isRoyal: isRoyal,
      );
      await firestore.collection('customers').doc(id).set(newCustomer.toMap());
    } else {
      final data = existingDoc.data();
      final existingModel = CustomerModel.fromMap(data);
      final int newOrders = existingModel.totalOrders + (forceRoyal && orderAmount == 0 ? 0 : 1);
      final double newSpent = existingModel.totalSpent + orderAmount;
      final int newPoints = existingModel.loyaltyPoints + pointsEarned;

      final bool autoRoyal = royalSettings.autoRoyalEnabled &&
          (newOrders >= royalSettings.minOrdersForRoyal ||
              newSpent >= royalSettings.minSpentForRoyal);
      final bool newIsRoyal = existingModel.isRoyal || forceRoyal || autoRoyal;

      await existingDoc.reference.update({
        'name': trimmedName,
        'nameLower': normalizedName,
        'totalOrders': newOrders,
        'totalSpent': newSpent,
        'loyaltyPoints': newPoints,
        'isRoyal': newIsRoyal,
      });
    }
  }
}
