import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/inventory_model.dart';

class InventoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Stream<List<InventoryItemModel>> getInventoryItems() {
    String shop = _shopId;
    return _firestore
        .collection('inventory')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => InventoryItemModel.fromMap(doc.data()))
          .where((i) {
            if (shop == 'default_shop') {
              return i.shopId == shop || i.shopId == 'default_shop' || i.shopId.isEmpty;
            } else {
              return i.shopId == shop;
            }
          })
          .toList();
    });
  }

  Future<void> saveInventoryItem(InventoryItemModel item) async {
    String shop = _shopId;
    InventoryItemModel itemToSave = InventoryItemModel(
      id: item.id,
      shopId: shop,
      itemName: item.itemName,
      quantity: item.quantity,
      unit: item.unit,
      minStockAlert: item.minStockAlert,
    );
    await _firestore
        .collection('inventory')
        .doc(item.id)
        .set(itemToSave.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteInventoryItem(String id) async {
    await _firestore.collection('inventory').doc(id).delete();
  }
}
