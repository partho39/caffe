import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/order_model.dart';
import '../customer/customer_service.dart';

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create Order with Atomic Transaction (Table Locking)
  Future<void> createOrder(OrderModel order) async {
    await _firestore.runTransaction((transaction) async {
      // 1. Check Table Status atomically
      final tableQuery = await _firestore
          .collection('tables')
          .where('tableNumber', isEqualTo: order.tableNumber)
          .get();

      if (tableQuery.docs.isEmpty) {
        throw Exception('Table does not exist.');
      }

      final tableDoc = tableQuery.docs.first;
      final tableData = tableDoc.data();
      final String status = tableData['status'] ?? 'available';
      final String? currentCustomer = tableData['currentCustomerName'];

      // If occupied by someone else, prevent race condition
      if (status == 'occupied' && currentCustomer != null && currentCustomer != order.customerName) {
        throw Exception('Table ${order.tableNumber} is currently locked by another customer ($currentCustomer).');
      }

      // 2. Save Order
      final orderRef = _firestore.collection('orders').doc(order.id);
      transaction.set(orderRef, order.toMap());

      // 3. Lock / Update Table to Occupied
      transaction.update(tableDoc.reference, {
        'status': 'occupied',
        'currentCustomerName': order.customerName,
      });
    });
  }

  // Stream all live orders
  Stream<List<OrderModel>> getOrders() {
    return _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.data()))
          .toList();
    });
  }

  // Update order status
  Future<void> updateOrderStatus(String orderId, String status) async {
    await _firestore.collection('orders').doc(orderId).update({
      'status': status,
    });

    if (status == 'completed') {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists && doc.data() != null) {
        final order = OrderModel.fromMap(doc.data()!);
        await CustomerService.updateCustomerLoyalty(order.customerName, order.totalPrice);
      }
    }
  }

  // Update payment status
  Future<void> updatePaymentStatus(String orderId, String paymentStatus) async {
    await _firestore.collection('orders').doc(orderId).update({
      'paymentStatus': paymentStatus,
    });
  }
}
