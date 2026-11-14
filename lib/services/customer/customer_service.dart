import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/customer_model.dart';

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

  // Update or add customer loyalty points when an order is completed
  static Future<void> updateCustomerLoyalty(String shopId, String customerName, double orderAmount) async {
    final firestore = FirebaseFirestore.instance;
    final query = await firestore
        .collection('customers')
        .where('name', isEqualTo: customerName)
        .get();

    int pointsEarned = (orderAmount / 100).floor(); // 1 point per ৳100 spent

    if (query.docs.isEmpty) {
      // Create new customer record
      String id = firestore.collection('customers').doc().id;
      String safeId = id.length >= 6 ? id.substring(0, 6) : id.padRight(6, '0');
      String cardCode = 'LC-${safeId.toUpperCase()}';
      CustomerModel newCustomer = CustomerModel(
        id: id,
        shopId: shopId,
        name: customerName,
        cardCode: cardCode,
        totalOrders: 1,
        totalSpent: orderAmount,
        loyaltyPoints: pointsEarned,
      );
      await firestore.collection('customers').doc(id).set(newCustomer.toMap());
    } else {
      // Update existing customer
      final doc = query.docs.first;
      final data = doc.data();
      int currentOrders = data['totalOrders'] ?? 0;
      double currentSpent = (data['totalSpent'] ?? 0.0).toDouble();
      int currentPoints = data['loyaltyPoints'] ?? 0;

      await doc.reference.update({
        'totalOrders': currentOrders + 1,
        'totalSpent': currentSpent + orderAmount,
        'loyaltyPoints': currentPoints + pointsEarned,
      });
    }
  }
}
