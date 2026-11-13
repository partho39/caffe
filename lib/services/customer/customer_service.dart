import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/customer_model.dart';

class CustomerService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<CustomerModel>> getCustomers() {
    return _firestore
        .collection('customers')
        .orderBy('loyaltyPoints', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => CustomerModel.fromMap(doc.data()))
          .toList();
    });
  }

  // Update or add customer loyalty points when an order is completed
  static Future<void> updateCustomerLoyalty(String customerName, double orderAmount) async {
    final firestore = FirebaseFirestore.instance;
    final query = await firestore
        .collection('customers')
        .where('name', isEqualTo: customerName)
        .get();

    int pointsEarned = (orderAmount / 100).floor(); // 1 point per ৳100 spent

    if (query.docs.isEmpty) {
      // Create new customer record
      String id = firestore.collection('customers').doc().id;
      CustomerModel newCustomer = CustomerModel(
        id: id,
        name: customerName,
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
