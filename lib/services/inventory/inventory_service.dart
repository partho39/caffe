import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/inventory_model.dart';

class InventoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<InventoryItemModel>> getInventoryItems() {
    return _firestore.collection('inventory').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => InventoryItemModel.fromMap(doc.data()))
          .toList();
    });
  }

  Future<void> saveInventoryItem(InventoryItemModel item) async {
    await _firestore
        .collection('inventory')
        .doc(item.id)
        .set(item.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteInventoryItem(String id) async {
    await _firestore.collection('inventory').doc(id).delete();
  }
}
