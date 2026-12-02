import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../core/config/subscription_config.dart';
import '../../models/payment_request_model.dart';
import '../../models/subscription_model.dart';

class BillingService extends ChangeNotifier {
  static final BillingService _instance = BillingService._internal();
  factory BillingService() => _instance;
  BillingService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _welcomeOfferSub;

  SubscriptionModel _currentSubscription = SubscriptionModel.free();
  String _userRole = 'admin';
  bool _welcomePromoEligible = false;
  bool _welcomePromoUsed = false;
  bool _isNewUserOfferEnabled = true;
  bool _initialized = false;

  SubscriptionModel get currentSubscription => _currentSubscription;

  bool get isNewUserOfferEnabled => _isNewUserOfferEnabled;
  bool get welcomePromoEligible => _welcomePromoEligible;
  bool get welcomePromoUsed => _welcomePromoUsed;

  bool get canUseNewUserWelcomePromo =>
      !isSuperAdmin &&
      _isNewUserOfferEnabled &&
      _welcomePromoEligible &&
      !_welcomePromoUsed &&
      _currentSubscription.planId == 'free' &&
      _currentSubscription.status == 'free';

  bool get isSuperAdmin {
    final user = _auth.currentUser;
    if (user == null) return false;
    return SubscriptionConfig.isSuperAdminEmail(user.email) ||
        _userRole == 'super_admin';
  }

  bool get isProActive {
    if (isSuperAdmin) return true;
    return _currentSubscription.isPremium;
  }

  bool get isExpiringSoon =>
      !isSuperAdmin && _currentSubscription.isExpiringSoon;

  int get daysRemaining => _currentSubscription.daysRemaining;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    _listenToNewUserOfferSetting();

    _authSub = _auth.authStateChanges().listen((user) {
      _userDocSub?.cancel();
      if (user == null) {
        _currentSubscription = SubscriptionModel.free();
        _userRole = 'admin';
        _welcomePromoEligible = false;
        _welcomePromoUsed = false;
        notifyListeners();
      } else {
        _listenToUserDoc(user.uid);
      }
    });

    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      _listenToUserDoc(currentUser.uid);
    }
  }

  void _listenToNewUserOfferSetting() {
    _welcomeOfferSub?.cancel();
    _welcomeOfferSub = _firestore
        .collection('settings')
        .doc('new_user_promo')
        .snapshots()
        .listen((doc) {
      final enabled = !doc.exists || (doc.data()?['enabled'] != false);
      if (_isNewUserOfferEnabled != enabled) {
        _isNewUserOfferEnabled = enabled;
        notifyListeners();
      }
    }, onError: (e) {
      debugPrint('Error listening to new_user_promo setting: $e');
    });
  }

  static Future<bool> fetchNewUserOfferEnabled({
    FirebaseFirestore? firestore,
  }) async {
    final fs = firestore ?? FirebaseFirestore.instance;
    try {
      final doc = await fs.collection('settings').doc('new_user_promo').get();
      if (!doc.exists || doc.data() == null) return true;
      return doc.data()!['enabled'] != false;
    } catch (_) {
      return false;
    }
  }

  void _listenToUserDoc(String uid) {
    _userDocSub = _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((doc) {
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        _userRole = (data['role'] as String?) ?? 'admin';
        _welcomePromoEligible = data['welcomePromoEligible'] == true;
        _welcomePromoUsed = data['welcomePromoUsed'] == true;
        _currentSubscription = SubscriptionModel.fromMap(
          data['subscription'] is Map<String, dynamic>
              ? data['subscription'] as Map<String, dynamic>
              : null,
        );
      } else {
        _userRole = 'admin';
        _welcomePromoEligible = false;
        _welcomePromoUsed = false;
        _currentSubscription = SubscriptionModel.free();
      }
      notifyListeners();
    }, onError: (e) {
      debugPrint('Error listening to user subscription: $e');
    });
  }

  Future<void> checkSubscriptionStatus() async {
    final user = _auth.currentUser;
    if (user == null) {
      _currentSubscription = SubscriptionModel.free();
      _welcomePromoEligible = false;
      _welcomePromoUsed = false;
      notifyListeners();
      return;
    }
    try {
      _isNewUserOfferEnabled = await fetchNewUserOfferEnabled(firestore: _firestore);
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        _userRole = (data['role'] as String?) ?? 'admin';
        _welcomePromoEligible = data['welcomePromoEligible'] == true;
        _welcomePromoUsed = data['welcomePromoUsed'] == true;
        _currentSubscription = SubscriptionModel.fromMap(
          data['subscription'] is Map<String, dynamic>
              ? data['subscription'] as Map<String, dynamic>
              : null,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed to refresh subscription status: $e');
    }
  }

  /// Validates a subscription promo code and returns (promoDocId, discountAmount, finalAmount).
  Future<({String promoDocId, String code, int discountAmount, int finalAmount})>
      validateSubscriptionPromo({
    required String code,
    required String planId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('প্রোমো কোড ব্যবহার করতে অনুগ্রহ করে লগইন করুন।');
    }

    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw Exception('প্রোমো কোড লিখুন।');
    }
    final plan = SubscriptionConfig.getPlanById(planId);
    if (plan == null) {
      throw Exception('অবৈধ সাবস্ক্রিপশন প্ল্যান।');
    }

    if (normalized == SubscriptionConfig.newUserPromoCode) {
      await _validateNewUserWelcomePromoEligibility(user: user, planId: planId);
      return (
        promoDocId: 'WELCOME_${SubscriptionConfig.newUserPromoCode}',
        code: normalized,
        discountAmount: SubscriptionConfig.monthly.priceBdt,
        finalAmount: 0,
      );
    }

    final query = await _firestore
        .collection('subscription_promos')
        .where('code', isEqualTo: normalized)
        .limit(1)
        .get();
    if (query.docs.isEmpty) {
      throw Exception('প্রোমো কোডটি সঠিক নয়।');
    }

    final doc = query.docs.first;
    final data = doc.data();
    if (data['isActive'] == false) {
      throw Exception('এই প্রোমো কোডটি বর্তমানে বন্ধ আছে।');
    }
    if (data['expiresAt'] != null) {
      final exp = DateTime.tryParse(data['expiresAt'].toString());
      if (exp != null && DateTime.now().isAfter(exp)) {
        throw Exception('এই প্রোমো কোডের মেয়াদ শেষ হয়ে গেছে।');
      }
    }
    final maxUses = (data['maxUses'] as num?)?.toInt();
    final usedCount = (data['usedCount'] as num?)?.toInt() ?? 0;
    if (maxUses != null && usedCount >= maxUses) {
      throw Exception('এই প্রোমো কোডটির ব্যবহার সীমা শেষ।');
    }

    final applicablePlan = (data['applicablePlan'] ?? 'all').toString();
    if (applicablePlan != 'all' && applicablePlan != planId) {
      throw Exception('এই প্রোমো কোডটি নির্বাচিত প্ল্যানের জন্য প্রযোজ্য নয়।');
    }

    // Enforce single use per account via redemption ledger + legacy payment history check.
    final redemptionDoc = await _firestore
        .collection('subscription_promos')
        .doc(doc.id)
        .collection('redemptions')
        .doc(user.uid)
        .get();
    if (redemptionDoc.exists) {
      throw Exception(
        'আপনি ইতিমধ্যেই এই প্রোমো কোডটি ব্যবহার করেছেন। একটি অ্যাকাউন্টে একই প্রোমো কোড একবারই ব্যবহার করা যায়।',
      );
    }

    final existingReqs = await _firestore
        .collection('payment_requests')
        .where('uid', isEqualTo: user.uid)
        .get();
    final alreadyUsedInHistory = existingReqs.docs.any((d) {
      final reqData = d.data();
      final reqPromo =
          (reqData['promoCode'] ?? '').toString().trim().toUpperCase();
      final reqStatus = (reqData['status'] ?? 'pending').toString();
      return reqPromo == normalized && reqStatus != 'rejected';
    });
    if (alreadyUsedInHistory) {
      throw Exception(
        'আপনি ইতিমধ্যেই এই প্রোমো কোডটি ব্যবহার করেছেন। একটি অ্যাকাউন্টে একই প্রোমো কোড একবারই ব্যবহার করা যায়।',
      );
    }

    final discountType = (data['discountType'] ?? 'percentage').toString();
    final discountValue = (data['discountValue'] as num?)?.toDouble() ?? 0.0;
    int discount = 0;
    if (discountType == 'percentage') {
      discount = (plan.priceBdt * (discountValue / 100.0)).round();
    } else {
      discount = discountValue.round();
    }
    if (discount > plan.priceBdt) discount = plan.priceBdt;
    if (discount < 0) discount = 0;

    return (
      promoDocId: doc.id,
      code: normalized,
      discountAmount: discount,
      finalAmount: plan.priceBdt - discount,
    );
  }

  /// Submits a manual bKash Send Money payment request with atomic TrxID deduplication.
  Future<void> submitBkashPaymentRequest({
    required String planId,
    required String senderPhone,
    required String trxId,
    String? promoCode,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('অনুগ্রহ করে প্রথমে লগইন করুন।');
    }

    final plan = SubscriptionConfig.getPlanById(planId);
    if (plan == null) {
      throw Exception('অবৈধ সাবস্ক্রিপশন প্ল্যান।');
    }

    int finalAmount = plan.priceBdt;
    String? appliedPromoCode;
    int? discountAmount;
    String? promoDocId;

    if (promoCode != null && promoCode.trim().isNotEmpty) {
      final promoRes = await validateSubscriptionPromo(
        code: promoCode,
        planId: planId,
      );
      finalAmount = promoRes.finalAmount;
      appliedPromoCode = promoRes.code;
      discountAmount = promoRes.discountAmount;
      promoDocId = promoRes.promoDocId;
    }

    late final String cleanPhone;
    late final String normalizedTrxId;

    if (finalAmount == 0 && appliedPromoCode != null) {
      // 100% free promo request: no bKash Send Money required; generate a
      // valid unique ledger code so TrxID deduplication and rules still hold.
      cleanPhone = '01700000000';
      final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
      final uidSuffix = user.uid
          .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
          .toUpperCase();
      final shortUid =
          uidSuffix.length >= 4 ? uidSuffix.substring(0, 4) : uidSuffix.padRight(4, '0');
      normalizedTrxId = 'FREE$ts$shortUid';
    } else {
      cleanPhone = senderPhone.trim();
      if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(cleanPhone)) {
        throw Exception('সঠিক ১১ সংখ্যার বিকাশ নম্বর দিন (যেমন: 017XXXXXXXX)।');
      }

      normalizedTrxId = trxId.trim().toUpperCase();
      if (normalizedTrxId.length < 6 ||
          normalizedTrxId.length > 30 ||
          !RegExp(r'^[A-Z0-9]+$').hasMatch(normalizedTrxId)) {
        throw Exception('সঠিক bKash TrxID দিন (শুধুমাত্র অক্ষর ও সংখ্যা)।');
      }
    }

    final reqRef = _firestore.collection('payment_requests').doc();
    final trxRef = _firestore.collection('used_trx_ids').doc(normalizedTrxId);

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userName =
        (userDoc.data()?['name'] as String?) ?? user.displayName ?? 'Shop Owner';

    final now = DateTime.now();
    final request = PaymentRequestModel(
      id: reqRef.id,
      uid: user.uid,
      shopId: user.uid,
      userEmail: user.email ?? '',
      userName: userName,
      planId: plan.id,
      amount: finalAmount,
      senderPhone: cleanPhone,
      trxId: normalizedTrxId,
      status: 'pending',
      promoId: promoDocId,
      promoCode: appliedPromoCode,
      discountAmount: discountAmount,
      createdAt: now,
    );

    final batch = _firestore.batch();
    batch.set(trxRef, {
      'trxId': normalizedTrxId,
      'requestId': reqRef.id,
      'uid': user.uid,
      'createdAt': now.toIso8601String(),
    });
    batch.set(reqRef, request.toMap());
    if (promoDocId != null && appliedPromoCode != null) {
      final promoRef =
          _firestore.collection('subscription_promos').doc(promoDocId);
      final redemptionRef = promoRef.collection('redemptions').doc(user.uid);
      batch.set(redemptionRef, {
        'uid': user.uid,
        'promoId': promoDocId,
        'code': appliedPromoCode,
        'requestId': reqRef.id,
        'createdAt': now.toIso8601String(),
      });
      batch.update(
        promoRef,
        {'usedCount': FieldValue.increment(1)},
      );
    }

    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          promoDocId != null
              ? 'এই প্রোমো কোডটি ইতিমধ্যেই এই অ্যাকাউন্টে ব্যবহৃত হয়েছে অথবা পেমেন্ট/TrxID তথ্য সঠিক নয়!'
              : 'এই TrxID ($normalizedTrxId) ইতিমধ্যেই ব্যবহার করা হয়েছে অথবা পেমেন্ট তথ্য সঠিক নয়!',
        );
      }
      rethrow;
    }
  }

  Stream<List<PaymentRequestModel>> watchMyPaymentRequests() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _firestore
        .collection('payment_requests')
        .where('uid', isEqualTo: user.uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PaymentRequestModel.fromMap(d.data()))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<PaymentRequestModel>> watchAllPaymentRequests() {
    return _firestore
        .collection('payment_requests')
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PaymentRequestModel.fromMap(d.data()))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Super Admin: Approve a pending payment request and activate user + shop premium.
  Future<void> approvePaymentRequest(PaymentRequestModel request) async {
    if (!isSuperAdmin) {
      throw Exception('শুধুমাত্র সুপার অ্যাডমিন অনুমোদন করতে পারবেন।');
    }
    final plan = SubscriptionConfig.getPlanById(request.planId);
    if (plan == null) {
      throw Exception('প্ল্যান খুঁজে পাওয়া যায়নি।');
    }

    final reqRef = _firestore.collection('payment_requests').doc(request.id);
    final userRef = _firestore.collection('users').doc(request.uid);
    final shopRef = _firestore.collection('shops').doc(request.shopId);

    final now = DateTime.now();
    final adminEmail = _auth.currentUser?.email ?? SubscriptionConfig.superAdminEmail;

    await _firestore.runTransaction((tx) async {
      final reqSnap = await tx.get(reqRef);
      if (!reqSnap.exists) {
        throw Exception('পেমেন্ট রিকোয়েস্ট পাওয়া যায়নি।');
      }
      final currentStatus = reqSnap.data()?['status'];
      if (currentStatus != 'pending') {
        throw Exception('এই রিকোয়েস্টটি ইতিমধ্যেই $currentStatus অবস্থায় আছে।');
      }

      final userSnap = await tx.get(userRef);
      DateTime baseDate = now;
      if (userSnap.exists && userSnap.data() != null) {
        final existingSub = SubscriptionModel.fromMap(
          userSnap.data()!['subscription'] is Map<String, dynamic>
              ? userSnap.data()!['subscription'] as Map<String, dynamic>
              : null,
        );
        if (existingSub.isPremium &&
            !existingSub.isLifetime &&
            existingSub.expiresAt != null &&
            existingSub.expiresAt!.isAfter(now)) {
          baseDate = existingSub.expiresAt!;
        }
      }

      final DateTime? newExpiresAt = plan.durationDays == null
          ? null
          : baseDate.add(Duration(days: plan.durationDays!));

      final newSubscription = SubscriptionModel(
        planId: plan.id,
        status: 'active',
        startedAt: now,
        expiresAt: newExpiresAt,
        lastRequestId: request.id,
      );

      tx.update(reqRef, {
        'status': 'approved',
        'reviewedAt': now.toIso8601String(),
        'reviewedBy': adminEmail,
      });

      tx.set(
        userRef,
        {'subscription': newSubscription.toMap()},
        SetOptions(merge: true),
      );

      tx.set(
        shopRef,
        {
          'isPremium': true,
          'premiumPlanId': plan.id,
          'premiumExpiresAt': newExpiresAt?.toIso8601String(),
        },
        SetOptions(merge: true),
      );
    });
  }

  /// Super Admin: Reject a pending payment request and release any locked promo redemption.
  Future<void> rejectPaymentRequest(
    PaymentRequestModel request, {
    String? reason,
  }) async {
    if (!isSuperAdmin) {
      throw Exception('শুধুমাত্র সুপার অ্যাডমিন বাতিল করতে পারবেন।');
    }

    final reqRef = _firestore.collection('payment_requests').doc(request.id);
    final now = DateTime.now();
    final adminEmail = _auth.currentUser?.email ?? SubscriptionConfig.superAdminEmail;

    await _firestore.runTransaction((tx) async {
      final reqSnap = await tx.get(reqRef);
      if (!reqSnap.exists) {
        throw Exception('পেমেন্ট রিকোয়েস্ট পাওয়া যায়নি।');
      }
      final reqData = reqSnap.data() ?? {};
      if (reqData['status'] != 'pending') {
        throw Exception('এই রিকোয়েস্টটি ইতিমধ্যেই ${reqData['status']} অবস্থায় আছে।');
      }

      final promoId = (reqData['promoId'] as String?)?.trim();
      DocumentSnapshot<Map<String, dynamic>>? promoSnap;
      DocumentReference<Map<String, dynamic>>? promoRef;
      DocumentReference<Map<String, dynamic>>? redemptionRef;
      if (promoId != null && promoId.isNotEmpty) {
        promoRef = _firestore.collection('subscription_promos').doc(promoId);
        redemptionRef = promoRef.collection('redemptions').doc(request.uid);
        promoSnap = await tx.get(promoRef);
      }

      tx.update(reqRef, {
        'status': 'rejected',
        'rejectReason': (reason != null && reason.trim().isNotEmpty)
            ? reason.trim()
            : 'TrxID বা পরিমাণ মেলেনি',
        'reviewedAt': now.toIso8601String(),
        'reviewedBy': adminEmail,
      });

      if (redemptionRef != null) {
        tx.delete(redemptionRef);
      }
      if (promoRef != null && promoSnap != null && promoSnap.exists) {
        final currentUsed = (promoSnap.data()?['usedCount'] as num?)?.toInt() ?? 0;
        if (currentUsed > 0) {
          tx.update(promoRef, {'usedCount': FieldValue.increment(-1)});
        }
      }
    });
  }

  Future<void> _validateNewUserWelcomePromoEligibility({
    required User user,
    required String planId,
  }) async {
    final offerEnabled = await fetchNewUserOfferEnabled(firestore: _firestore);
    if (!offerEnabled) {
      throw Exception('CAFE100 নতুন অ্যাকাউন্ট অফারটি বর্তমানে বন্ধ আছে।');
    }
    if (planId != SubscriptionConfig.monthly.id) {
      throw Exception('CAFE100 শুধুমাত্র প্রথম মাসের মাসিক প্রো (৩০ দিন) প্ল্যানের জন্য প্রযোজ্য।');
    }

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    if (!userDoc.exists || userData == null) {
      throw Exception('অ্যাকাউন্টের তথ্য পাওয়া যায়নি।');
    }
    if (userData['welcomePromoEligible'] != true) {
      throw Exception(
        'CAFE100 শুধুমাত্র নতুন খোলা অ্যাকাউন্টের প্রথম মাসের জন্য প্রযোজ্য।',
      );
    }
    if (userData['welcomePromoUsed'] == true) {
      throw Exception('আপনি ইতিমধ্যেই আপনার প্রথম মাসের CAFE100 অফারটি ব্যবহার করেছেন।');
    }

    final subMap = userData['subscription'] is Map<String, dynamic>
        ? userData['subscription'] as Map<String, dynamic>
        : null;
    final currentPlanId = (subMap?['planId'] ?? 'free').toString();
    final currentStatus = (subMap?['status'] ?? 'free').toString();
    if (currentPlanId != 'free' || currentStatus != 'free') {
      throw Exception('CAFE100 শুধুমাত্র প্রথমবার ফ্রি প্ল্যান থাকা অবস্থায় চালু করা যায়।');
    }

    final redemptionDoc = await _firestore
        .collection('welcome_promo_redemptions')
        .doc(user.uid)
        .get();
    if (redemptionDoc.exists) {
      throw Exception('আপনি ইতিমধ্যেই CAFE100 ব্যবহার করেছেন।');
    }
  }

  /// Automatically activates 1-month Pro for eligible new accounts using CAFE100.
  Future<void> activateNewUserWelcomePromo() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('অনুগ্রহ করে প্রথমে লগইন করুন।');
    }

    await _validateNewUserWelcomePromoEligibility(
      user: user,
      planId: SubscriptionConfig.monthly.id,
    );

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userName =
        (userDoc.data()?['name'] as String?) ?? user.displayName ?? 'Shop Owner';

    final now = DateTime.now();
    final expiresAt =
        now.add(const Duration(days: SubscriptionConfig.newUserPromoDurationDays));
    final expiresTimestamp = Timestamp.fromDate(expiresAt);

    final userRef = _firestore.collection('users').doc(user.uid);
    final shopRef = _firestore.collection('shops').doc(user.uid);
    final redemptionRef =
        _firestore.collection('welcome_promo_redemptions').doc(user.uid);

    final batch = _firestore.batch();
    batch.set(redemptionRef, {
      'uid': user.uid,
      'email': user.email ?? '',
      'name': userName,
      'code': SubscriptionConfig.newUserPromoCode,
      'planId': SubscriptionConfig.monthly.id,
      'durationDays': SubscriptionConfig.newUserPromoDurationDays,
      'redeemedAt': FieldValue.serverTimestamp(),
      'expiresAt': expiresTimestamp,
    });
    batch.update(userRef, {
      'welcomePromoUsed': true,
      'welcomePromoCode': SubscriptionConfig.newUserPromoCode,
      'welcomePromoRedeemedAt': FieldValue.serverTimestamp(),
      'subscription': {
        'planId': SubscriptionConfig.monthly.id,
        'status': 'active',
        'startedAt': FieldValue.serverTimestamp(),
        'expiresAt': expiresTimestamp,
        'lastRequestId': '${SubscriptionConfig.newUserPromoCode}_${user.uid}',
      },
    });
    batch.set(
      shopRef,
      {
        'isPremium': true,
        'premiumPlanId': SubscriptionConfig.monthly.id,
        'premiumExpiresAt': expiresTimestamp,
      },
      SetOptions(merge: true),
    );

    try {
      await batch.commit();
      await checkSubscriptionStatus();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          'CAFE100 অফারটি বর্তমানে বন্ধ আছে অথবা এই অ্যাকাউন্টটির জন্য প্রযোজ্য নয়।',
        );
      }
      rethrow;
    }
  }

  /// Helper to check if a shop document's public premium fields are currently active.
  static bool isShopDataPremium(Map<String, dynamic>? shopData) {
    if (shopData == null) return false;
    final isPremium = shopData['isPremium'] == true;
    if (!isPremium) return false;
    final planId = shopData['premiumPlanId'] as String?;
    if (planId == 'lifetime') return true;
    final rawExpires = shopData['premiumExpiresAt'];
    DateTime? expiresAt;
    if (rawExpires is Timestamp) {
      expiresAt = rawExpires.toDate();
    } else if (rawExpires is DateTime) {
      expiresAt = rawExpires;
    } else if (rawExpires is String && rawExpires.isNotEmpty) {
      expiresAt = DateTime.tryParse(rawExpires);
    }
    if (expiresAt == null) return false;
    return DateTime.now().isBefore(expiresAt);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _userDocSub?.cancel();
    _welcomeOfferSub?.cancel();
    super.dispose();
  }
}
