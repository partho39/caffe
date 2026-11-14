import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/expense_model.dart';

class ExpenseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Stream<List<ExpenseModel>> getExpenses() {
    String shop = _shopId;
    return _firestore
        .collection('expenses')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ExpenseModel.fromMap(doc.data()))
          .where((e) {
            if (shop == 'default_shop') {
              return e.shopId == shop || e.shopId == 'default_shop' || e.shopId.isEmpty;
            } else {
              return e.shopId == shop;
            }
          })
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    });
  }

  Future<void> saveExpense(ExpenseModel expense) async {
    String shop = _shopId;
    ExpenseModel expenseToSave = ExpenseModel(
      id: expense.id,
      shopId: shop,
      title: expense.title,
      amount: expense.amount,
      category: expense.category,
      date: expense.date,
    );
    await _firestore
        .collection('expenses')
        .doc(expense.id)
        .set(expenseToSave.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteExpense(String id) async {
    await _firestore.collection('expenses').doc(id).delete();
  }
}
