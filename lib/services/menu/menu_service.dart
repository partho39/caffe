import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';

class MenuService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _shopId => _auth.currentUser?.uid;

  // Categories Stream for current shop strictly
  Stream<List<CategoryModel>> getCategories({String? shopId}) {
    String targetShop = shopId ?? _shopId ?? 'default_shop';
    return _firestore
        .collection('categories')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => CategoryModel.fromMap(doc.data()))
          .where((c) {
            if (targetShop == 'default_shop') {
              return c.shopId == targetShop || c.shopId == 'default_shop' || c.shopId.isEmpty;
            } else {
              return c.shopId == targetShop;
            }
          })
          .toList();
    });
  }

  // Save Category
  Future<void> saveCategory(CategoryModel category) async {
    String shop = _shopId ?? 'default_shop';
    Map<String, dynamic> data = category.toMap();
    data['shopId'] = shop;
    await _firestore
        .collection('categories')
        .doc(category.id)
        .set(data, SetOptions(merge: true));
  }

  // Delete Category
  Future<void> deleteCategory(String id) async {
    await _firestore.collection('categories').doc(id).delete();
  }

  // Menu Items Stream for current shop strictly
  Stream<List<MenuItemModel>> getMenuItems({String? shopId}) {
    String targetShop = shopId ?? _shopId ?? 'default_shop';
    return _firestore
        .collection('menu_items')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MenuItemModel.fromMap(doc.data()))
          .where((m) {
            if (targetShop == 'default_shop') {
              return m.shopId == targetShop || m.shopId == 'default_shop' || m.shopId.isEmpty;
            } else {
              return m.shopId == targetShop;
            }
          })
          .toList();
    });
  }

  // Save Menu Item
  Future<void> saveMenuItem(MenuItemModel item) async {
    String shop = _shopId ?? 'default_shop';
    Map<String, dynamic> data = item.toMap();
    data['shopId'] = shop;
    await _firestore
        .collection('menu_items')
        .doc(item.id)
        .set(data, SetOptions(merge: true));
  }

  // Delete Menu Item
  Future<void> deleteMenuItem(String id) async {
    await _firestore.collection('menu_items').doc(id).delete();
  }
}
