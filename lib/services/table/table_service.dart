import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/table_model.dart';

class TableService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Stream of tables
  Stream<List<TableModel>> getTables() {
    return _firestore
        .collection('tables')
        .orderBy('tableNumber')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => TableModel.fromMap(doc.data()))
          .toList();
    });
  }

  // Initialize default tables if not present
  Future<void> initializeDefaultTables() async {
    final querySnapshot = await _firestore.collection('tables').get();
    if (querySnapshot.docs.isEmpty) {
      for (int i = 1; i <= 10; i++) {
        TableModel table = TableModel(
          id: 'table_$i',
          tableNumber: i,
          name: 'Table $i',
          status: 'available',
        );
        await _firestore.collection('tables').doc(table.id).set(table.toMap());
      }
    }
  }

  // Add a new custom table
  Future<void> addTable(int tableNumber, String name) async {
    String id = 'table_${DateTime.now().millisecondsSinceEpoch}';
    TableModel table = TableModel(
      id: id,
      tableNumber: tableNumber,
      name: name,
      status: 'available',
    );
    await _firestore.collection('tables').doc(id).set(table.toMap());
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
