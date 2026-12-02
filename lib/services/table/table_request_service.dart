import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/table_request_model.dart';

class TableRequestService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Future<void> sendRequest(TableRequestModel request) async {
    await _firestore
        .collection('table_requests')
        .doc(request.id)
        .set(request.toMap());
  }

  Stream<List<TableRequestModel>> getPendingRequests() {
    final shop = _shopId;
    return _firestore
        .collection('table_requests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => TableRequestModel.fromMap(doc.data()))
          .where((r) =>
              shop == 'default_shop' ||
              r.shopId == shop ||
              r.shopId == 'default_shop' ||
              r.shopId.isEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  Future<void> resolveRequest(String id) async {
    await _firestore.collection('table_requests').doc(id).update({
      'status': 'resolved',
    });
  }
}
