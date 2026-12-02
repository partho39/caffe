import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/order_model.dart';
import '../customer/customer_service.dart';

class OrderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _findShopTables(
    String shopId,
    int tableNumber,
  ) async {
    final query = await _firestore
        .collection('tables')
        .where('tableNumber', isEqualTo: tableNumber)
        .get();
    return query.docs.where((doc) {
      final tShop = (doc.data()['shopId'] ?? 'default_shop').toString();
      if (shopId == 'default_shop') {
        return tShop == 'default_shop' || tShop.isEmpty;
      }
      return tShop == shopId;
    }).toList();
  }

  // Create Order with Table Status Check
  Future<void> createOrder(OrderModel order, {String? tableId}) async {
    if (order.items.length > 30) {
      throw Exception('Maximum 30 distinct items allowed per order.');
    }

    DocumentSnapshot? tableDoc;

    if (tableId != null && tableId.isNotEmpty) {
      try {
        tableDoc = await _firestore.collection('tables').doc(tableId).get();
      } catch (_) {}
    }

    if (tableDoc == null || !tableDoc.exists) {
      final matched = await _findShopTables(order.shopId, order.tableNumber);
      if (matched.isNotEmpty) {
        tableDoc = matched.first;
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

  // Add more items to an existing active order
  Future<void> addItemsToOrder(
    OrderModel existingOrder,
    List<OrderItemModel> newItems,
    double additionalSubtotal,
  ) async {
    final mergedItems = List<OrderItemModel>.from(existingOrder.items);
    for (final newItem in newItems) {
      final idx = mergedItems.indexWhere(
        (i) =>
            i.menuItemId == newItem.menuItemId &&
            i.customizationSummary == newItem.customizationSummary,
      );
      if (idx != -1) {
        final cur = mergedItems[idx];
        mergedItems[idx] = OrderItemModel(
          menuItemId: cur.menuItemId,
          name: cur.name,
          price: cur.price,
          quantity: cur.quantity + newItem.quantity,
          size: cur.size,
          sugarLevel: cur.sugarLevel,
          temperature: cur.temperature,
          note: cur.note,
        );
      } else {
        mergedItems.add(newItem);
      }
    }

    final newSubtotal = existingOrder.subtotalPrice + additionalSubtotal;
    final newTotal = (newSubtotal - existingOrder.discountAmount).clamp(0.0, double.infinity);

    await _firestore.collection('orders').doc(existingOrder.id).update({
      'items': mergedItems.map((e) => e.toMap()).toList(),
      'subtotalPrice': newSubtotal,
      'totalPrice': newTotal,
    });
  }

  // Cancel order while still pending
  Future<void> cancelPendingOrder(OrderModel order, {String? tableId}) async {
    await _firestore.collection('orders').doc(order.id).update({
      'status': 'cancelled',
    });

    if (tableId != null && tableId.isNotEmpty) {
      try {
        await _firestore.collection('tables').doc(tableId).update({
          'status': 'available',
          'currentCustomerName': null,
        });
      } catch (_) {}
    } else {
      final matched = await _findShopTables(order.shopId, order.tableNumber);
      for (var tDoc in matched) {
        await tDoc.reference.update({
          'status': 'available',
          'currentCustomerName': null,
        });
      }
    }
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

    if (status == 'completed' || status == 'delivered' || status == 'cancelled') {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists && doc.data() != null) {
        final order = OrderModel.fromMap(doc.data()!);
        if (status == 'completed' || status == 'delivered') {
          await CustomerService.updateCustomerLoyalty(
            order.shopId,
            order.customerName,
            order.totalPrice,
          );
        }

        // Automatically release table scoped to the order's shop
        final matched = await _findShopTables(order.shopId, order.tableNumber);
        for (var tDoc in matched) {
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
