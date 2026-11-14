import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/table_model.dart';

class TableService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _shopId => _auth.currentUser?.uid;

  // Stream of tables for current shop strictly
  Stream<List<TableModel>> getTables() {
    String shop = _shopId ?? 'default_shop';
    return _firestore
        .collection('tables')
        .snapshots()
        .map((snapshot) {
      final tables = snapshot.docs
          .map((doc) => TableModel.fromMap(doc.data()))
          .where((t) {
            if (shop == 'default_shop') {
              return t.shopId == shop || t.shopId == 'default_shop' || t.shopId.isEmpty;
            } else {
              return t.shopId == shop;
            }
          })
          .toList();
      tables.sort((a, b) => a.tableNumber.compareTo(b.tableNumber));
      return tables;
    });
  }

  // Add a new custom table
  Future<void> addTable(int tableNumber, String name) async {
    try {
      String shop = _shopId ?? 'default_shop';
      String id = _firestore.collection('tables').doc().id;
      TableModel table = TableModel(
        id: id,
        shopId: shop,
        tableNumber: tableNumber,
        name: name,
        status: 'available',
      );
      await _firestore.collection('tables').doc(id).set(table.toMap());
    } catch (e) {
      print('Error adding table: $e');
      rethrow;
    }
  }

  // Delete a table
  Future<void> deleteTable(String tableId) async {
    await _firestore.collection('tables').doc(tableId).delete();
  }

  // Update table status / customer
  Future<void> updateTableStatus(String tableId, String status, {String? customerName}) async {
    await _firestore.collection('tables').doc(tableId).update({
      'status': status,
      'currentCustomerName': customerName,
    });
  }

  // Release / Unlock Table
  Future<void> releaseTable(String tableId) async {
    await _firestore.collection('tables').doc(tableId).update({
      'status': 'available',
      'currentCustomerName': null,
    });
  }
}
