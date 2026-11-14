import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BillingService {
  static final BillingService _instance = BillingService._internal();
  factory BillingService() => _instance;
  BillingService._internal();

  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;
  
  static const String yearlySubscriptionId = 'coffeeshop_pro_yearly';
  static const String lifetimePurchaseId = 'coffeeshop_pro_lifetime';

  bool _isProActive = false;
  bool _isTestProOverride = false;

  bool get isProActive {
    if (kReleaseMode) {
      return _isProActive;
    }
    return _isTestProOverride || _isProActive;
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _isTestProOverride = prefs.getBool('test_pro_override') ?? false;
    _isProActive = prefs.getBool('is_pro_active') ?? false;

    final bool available = await _inAppPurchase.isAvailable();
    if (!available) {
      return;
    }

    final Stream<List<PurchaseDetails>> purchaseUpdated = _inAppPurchase.purchaseStream;
    _subscription = purchaseUpdated.listen((purchaseDetailsList) {
      _listenToPurchaseUpdated(purchaseDetailsList);
    }, onDone: () {
      _subscription.cancel();
    }, onError: (error) {});

    await checkSubscriptionStatus();
  }

  Future<void> setTestProOverride(bool value) async {
    if (kReleaseMode) return;
    _isTestProOverride = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('test_pro_override', value);
  }

  Future<void> checkSubscriptionStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _isProActive = prefs.getBool('is_pro_active') ?? _isProActive;

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // Free 1-year trial for new users based on account creation time
      final creationTime = user.metadata.creationTime;
      if (creationTime != null) {
        final daysSinceCreation = DateTime.now().difference(creationTime).inDays;
        if (daysSinceCreation <= 365) {
          _isProActive = true;
        }
      }

      try {
        final doc = await FirebaseFirestore.instance.collection('subscriptions').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          _isProActive = doc.data()?['isActive'] ?? _isProActive;
          await prefs.setBool('is_pro_active', _isProActive);
        }
      } catch (_) {}
    }
  }

  Future<List<ProductDetails>> getProProductDetails() async {
    const Set<String> ids = <String>{yearlySubscriptionId, lifetimePurchaseId};
    final ProductDetailsResponse response = await _inAppPurchase.queryProductDetails(ids);
    return response.productDetails;
  }

  Future<void> buyProPlan(ProductDetails productDetails) async {
    final PurchaseParam purchaseParam = PurchaseParam(productDetails: productDetails);
    if (productDetails.id == lifetimePurchaseId) {
      await _inAppPurchase.buyConsumable(purchaseParam: purchaseParam);
    } else {
      await _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);
    }
  }

  Future<void> restorePurchases() async {
    await _inAppPurchase.restorePurchases();
  }

  void _listenToPurchaseUpdated(List<PurchaseDetails> purchaseDetailsList) async {
    for (var purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.purchased ||
          purchaseDetails.status == PurchaseStatus.restored) {
        await _verifyAndSavePurchase(purchaseDetails);
      }
      if (purchaseDetails.pendingCompletePurchase) {
        await _inAppPurchase.completePurchase(purchaseDetails);
      }
    }
  }

  Future<void> _verifyAndScalePurchaseLocally(bool active) async {
    _isProActive = active;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_pro_active', active);
  }

  Future<void> _verifyAndSavePurchase(PurchaseDetails purchaseDetails) async {
    await _verifyAndScalePurchaseLocally(true);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance.collection('subscriptions').doc(user.uid).set({
          'userId': user.uid,
          'productId': purchaseDetails.productID,
          'purchaseId': purchaseDetails.purchaseID,
          'isActive': true,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }
  }

  void dispose() {
    _subscription.cancel();
  }
}
