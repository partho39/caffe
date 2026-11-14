import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/promo_code_model.dart';

class PromoCodeService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  Stream<List<PromoCodeModel>> getPromoCodes({String? shopId}) {
    String shop = shopId ?? _shopId;
    return _firestore
        .collection('promo_codes')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => PromoCodeModel.fromMap(doc.data()))
          .where((p) => p.shopId == shop || p.shopId == 'default_shop' || p.shopId.isEmpty)
          .toList();
    });
  }

  Future<void> savePromoCode(PromoCodeModel promo) async {
    String shop = _shopId;
    PromoCodeModel promoToSave = PromoCodeModel(
      id: promo.id,
      shopId: shop,
      code: promo.code,
      discountType: promo.discountType,
      discountValue: promo.discountValue,
      isActive: promo.isActive,
    );
    await _firestore.collection('promo_codes').doc(promo.id).set(promoToSave.toMap(), SetOptions(merge: true));
  }

  Future<void> deletePromoCode(String id) async {
    await _firestore.collection('promo_codes').doc(id).delete();
  }

  Future<double> applyPromoCode(String code, double subtotal, String shopId) async {
    final query = await _firestore
        .collection('promo_codes')
        .where('code', isEqualTo: code.trim().toUpperCase())
        .get();

    if (query.docs.isEmpty) {
      throw Exception('Invalid promo code.');
    }

    final promo = PromoCodeModel.fromMap(query.docs.first.data());

    if (!promo.isActive) {
      throw Exception('This promo code is inactive or expired.');
    }

    if (promo.shopId != 'default_shop' && promo.shopId.isNotEmpty && promo.shopId != shopId) {
      throw Exception('Promo code not valid for this shop.');
    }

    double discount = 0.0;
    if (promo.discountType == 'percentage') {
      discount = subtotal * (promo.discountValue / 100.0);
    } else {
      discount = promo.discountValue;
    }

    return discount > subtotal ? subtotal : discount;
  }
}
