import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/promo_code_model.dart';

class PromoApplyResult {
  final PromoCodeModel promo;
  final double discountAmount;

  PromoApplyResult({required this.promo, required this.discountAmount});
}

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
      shopId: promo.shopId.isNotEmpty && promo.shopId != 'default_shop' ? promo.shopId : shop,
      code: promo.code.trim().toUpperCase(),
      discountType: promo.discountType,
      discountValue: promo.discountValue,
      minOrderAmount: promo.minOrderAmount,
      maxUses: promo.maxUses,
      usedCount: promo.usedCount,
      expiresAt: promo.expiresAt,
      isActive: promo.isActive,
    );
    await _firestore
        .collection('promo_codes')
        .doc(promo.id)
        .set(promoToSave.toMap(), SetOptions(merge: true));
  }

  Future<void> togglePromoStatus(String id, bool isActive) async {
    await _firestore.collection('promo_codes').doc(id).update({
      'isActive': isActive,
    });
  }

  Future<void> deletePromoCode(String id) async {
    await _firestore.collection('promo_codes').doc(id).delete();
  }

  Future<PromoApplyResult> validateAndCalculate(
      String code, double subtotal, String shopId) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw Exception('Please enter a promo code.');
    }

    final query = await _firestore
        .collection('promo_codes')
        .where('code', isEqualTo: normalized)
        .get();

    if (query.docs.isEmpty) {
      throw Exception('Invalid promo code.');
    }

    final promo = PromoCodeModel.fromMap(query.docs.first.data());

    if (!promo.isActive) {
      throw Exception('This promo code is currently inactive.');
    }

    if (promo.isExpired) {
      throw Exception('This promo code has expired.');
    }

    if (promo.isUsageExhausted) {
      throw Exception('This promo code usage limit has been reached.');
    }

    if (promo.shopId != 'default_shop' &&
        promo.shopId.isNotEmpty &&
        shopId.isNotEmpty &&
        promo.shopId != shopId) {
      throw Exception('Promo code not valid for this shop.');
    }

    if (subtotal < promo.minOrderAmount) {
      throw Exception(
          'Minimum order of Tk ${promo.minOrderAmount.toStringAsFixed(0)} required for this code.');
    }

    double discount = 0.0;
    if (promo.discountType == 'percentage') {
      discount = subtotal * (promo.discountValue / 100.0);
    } else {
      discount = promo.discountValue;
    }

    if (discount > subtotal) discount = subtotal;

    return PromoApplyResult(promo: promo, discountAmount: discount);
  }

  Future<double> applyPromoCode(String code, double subtotal, String shopId) async {
    final result = await validateAndCalculate(code, subtotal, shopId);
    return result.discountAmount;
  }

  Future<void> incrementUsage(String code) async {
    try {
      final query = await _firestore
          .collection('promo_codes')
          .where('code', isEqualTo: code.trim().toUpperCase())
          .get();
      for (final doc in query.docs) {
        await doc.reference.update({
          'usedCount': FieldValue.increment(1),
        });
      }
    } catch (_) {}
  }
}
