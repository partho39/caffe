import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/order_model.dart';
import '../customer/customer_service.dart';

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  // Create Order with Table Status Check
  Future<void> createOrder(OrderModel order, {String? tableId}) async {
    if (order.items.length > 20) {
      throw Exception('Maximum 20 distinct items allowed per order.');
    }

    DocumentSnapshot? tableDoc;

    if (tableId != null && tableId.isNotEmpty) {
      try {
        tableDoc = await _firestore.collection('tables').doc(tableId).get();
      } catch (_) {}
    }

    if (tableDoc == null || !tableDoc.exists) {
      final tableQuery = await _firestore
          .collection('tables')
          .where('tableNumber', isEqualTo: order.tableNumber)
          .get();
      if (tableQuery.docs.isNotEmpty) {
        tableDoc = tableQuery.docs.first;
      }
    }

    if (tableDoc != null && tableDoc.exists) {
      await tableDoc.reference.update({
        'status': 'occupied',
        'currentCustomerName': order.customerName,
      });
    }

    final orderRef = _firestore.collection('orders').doc(order.id);
    await orderRef.set(order.toMap());
  }

  // Stream all live orders for current shop strictly
  Stream<List<OrderModel>> getOrders() {
    String shop = _shopId;
    return _firestore
        .collection('orders')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.data()))
          .where((o) {
            if (shop == 'default_shop') {
              return o.shopId == shop || o.shopId == 'default_shop' || o.shopId.isEmpty;
            } else {
              return o.shopId == shop;
            }
          })
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  // Update order status and auto release table when completed
  Future<void> updateOrderStatus(String orderId, String status) async {
    await _firestore.collection('orders').doc(orderId).update({
      'status': status,
    });

    if (status == 'completed' || status == 'delivered') {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists && doc.data() != null) {
        final order = OrderModel.fromMap(doc.data()!);
        await CustomerService.updateCustomerLoyalty(order.shopId, order.customerName, order.totalPrice);

        // Automatically release table
        final tableQuery = await _firestore
            .collection('tables')
            .where('tableNumber', isEqualTo: order.tableNumber)
            .get();
        for (var tDoc in tableQuery.docs) {
          await tDoc.reference.update({
            'status': 'available',
            'currentCustomerName': null,
          });
        }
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
