import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';

class MenuService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _shopId => _auth.currentUser?.uid;

  // Categories Stream for current shop
  Stream<List<CategoryModel>> getCategories({String? shopId}) {
    String? targetShop = shopId ?? _shopId;
    if (targetShop == null) {
      return _firestore
          .collection('categories')
          .snapshots()
          .map((snapshot) {
        return snapshot.docs
            .map((doc) => CategoryModel.fromMap(doc.data()))
            .toList();
      });
    }
    return _firestore
        .collection('categories')
        .where('shopId', isEqualTo: targetShop)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => CategoryModel.fromMap(doc.data()))
          .toList();
    });
  }

  // Save Category
  Future<void> saveCategory(CategoryModel category) async {
    if (_shopId == null) return;
    Map<String, dynamic> data = category.toMap();
    data['shopId'] = _shopId;
    await _firestore
        .collection('categories')
        .doc(category.id)
        .set(data, SetOptions(merge: true));
  }

  // Delete Category
  Future<void> deleteCategory(String id) async {
    await _firestore.collection('categories').doc(id).delete();
  }

  // Menu Items Stream for current shop
  Stream<List<MenuItemModel>> getMenuItems({String? shopId}) {
    String? targetShop = shopId ?? _shopId;
    if (targetShop == null) {
      return _firestore
          .collection('menu_items')
          .snapshots()
          .map((snapshot) {
        return snapshot.docs
            .map((doc) => MenuItemModel.fromMap(doc.data()))
            .toList();
      });
    }
    return _firestore
        .collection('menu_items')
        .where('shopId', isEqualTo: targetShop)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MenuItemModel.fromMap(doc.data()))
          .toList();
    });
  }

  // Save Menu Item
  Future<void> saveMenuItem(MenuItemModel item) async {
    if (_shopId == null) return;
    Map<String, dynamic> data = item.toMap();
    data['shopId'] = _shopId;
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
