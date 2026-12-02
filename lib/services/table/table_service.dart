import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/table_model.dart';

class TableService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _shopId => _auth.currentUser?.uid;

  /// Stream of tables strictly scoped to the current shop.
  Stream<List<TableModel>> getTables() {
    final uid = _shopId;
    final Query<Map<String, dynamic>> query = uid != null
        ? _firestore.collection('tables').where('shopId', isEqualTo: uid)
        : _firestore.collection('tables');

    return query.snapshots().map((snapshot) {
      final tables = snapshot.docs
          .map((doc) => TableModel.fromMap(doc.data(), docId: doc.id))
          .where((t) {
            if (t.id.isEmpty) return false;
            if (uid == null) {
              return t.shopId == 'default_shop' || t.shopId.isEmpty;
            }
            return t.shopId == uid;
          })
          .toList();
      tables.sort((a, b) => a.tableNumber.compareTo(b.tableNumber));
      return tables;
    });
  }

  /// Adds a single table, validating number range and shop-level uniqueness.
  Future<TableModel> addTable(int tableNumber, String name) async {
    final trimmedName = name.trim();
    if (tableNumber < 1 || tableNumber > 1000) {
      throw Exception('Table number must be between 1 and 1000.');
    }
    if (trimmedName.isEmpty) {
      throw Exception('Table name cannot be empty.');
    }
    if (trimmedName.length > 100) {
      throw Exception('Table name must be 100 characters or less.');
    }

    final shop = _shopId ?? 'default_shop';
    final existing = await _firestore
        .collection('tables')
        .where('shopId', isEqualTo: shop)
        .where('tableNumber', isEqualTo: tableNumber)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw Exception('Table $tableNumber ইতিমধ্যে যুক্ত আছে!');
    }

    final docRef = _firestore.collection('tables').doc();
    final table = TableModel(
      id: docRef.id,
      shopId: shop,
      tableNumber: tableNumber,
      name: trimmedName,
      status: 'available',
    );
    await docRef.set(table.toMap());
    return table;
  }

  /// Generates [tableNumbers] in a single atomic Firestore batch, skipping any
  /// numbers that already exist in the current shop.
  Future<List<TableModel>> addTablesBatch(
    List<int> tableNumbers, {
    String namePrefix = 'Table',
  }) async {
    final prefix = namePrefix.trim().isEmpty ? 'Table' : namePrefix.trim();
    final uniqueTargets = tableNumbers
        .where((n) => n >= 1 && n <= 1000)
        .toSet()
        .toList()
      ..sort();
    if (uniqueTargets.isEmpty) {
      throw Exception('No valid table numbers selected.');
    }

    final shop = _shopId ?? 'default_shop';
    final existingSnap = await _firestore
        .collection('tables')
        .where('shopId', isEqualTo: shop)
        .get();
    final existingNumbers = existingSnap.docs
        .map((d) => TableModel.fromMap(d.data(), docId: d.id).tableNumber)
        .toSet();

    final toCreate =
        uniqueTargets.where((n) => !existingNumbers.contains(n)).toList();
    if (toCreate.isEmpty) {
      throw Exception('নির্বাচিত সব টেবিল নম্বর ইতিমধ্যে যুক্ত আছে!');
    }

    final batch = _firestore.batch();
    final created = <TableModel>[];

    for (final num in toCreate) {
      final docRef = _firestore.collection('tables').doc();
      final table = TableModel(
        id: docRef.id,
        shopId: shop,
        tableNumber: num,
        name: '$prefix $num',
        status: 'available',
      );
      batch.set(docRef, table.toMap());
      created.add(table);
    }

    await batch.commit();
    return created;
  }

  /// Deletes a table document and cleans up pending service requests for it.
  Future<void> deleteTable(String tableId) async {
    final cleanId = tableId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid table ID: cannot delete.');
    }

    final docRef = _firestore.collection('tables').doc(cleanId);
    final snapshot = await docRef.get();

    await docRef.delete();

    // Best-effort cleanup of stale pending waiter/bill requests for this table.
    if (snapshot.exists && snapshot.data() != null) {
      try {
        final table = TableModel.fromMap(snapshot.data()!, docId: snapshot.id);
        final reqSnap = await _firestore
            .collection('table_requests')
            .where('tableNumber', isEqualTo: table.tableNumber)
            .get();
        final batch = _firestore.batch();
        var hasUpdates = false;
        for (final doc in reqSnap.docs) {
          final data = doc.data();
          if (data['shopId'] == table.shopId && data['status'] == 'pending') {
            batch.update(doc.reference, {'status': 'resolved'});
            hasUpdates = true;
          }
        }
        if (hasUpdates) {
          await batch.commit();
        }
      } catch (_) {
        // Ignore cleanup errors so deletion always succeeds cleanly.
      }
    }
  }

  /// Updates table occupancy status and optional customer name.
  Future<void> updateTableStatus(
    String tableId,
    String status, {
    String? customerName,
  }) async {
    final cleanId = tableId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid table ID.');
    }
    await _firestore.collection('tables').doc(cleanId).update({
      'status': status,
      'currentCustomerName': customerName,
    });
  }

  /// Releases / unlocks a table back to available.
  Future<void> releaseTable(String tableId) async {
    final cleanId = tableId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid table ID.');
    }
    await _firestore.collection('tables').doc(cleanId).update({
      'status': 'available',
      'currentCustomerName': null,
    });
  }
}
