import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../../../core/config/subscription_config.dart';
import '../../../models/subscription_model.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';

class AdminAlreadyReviewedException implements Exception {
  @override
  String toString() => AdminStrings.alreadyReviewedError;
}

class AdminFormatters {
  AdminFormatters._();

  static final NumberFormat _currencyFormatter = NumberFormat('#,##0', 'en_US');
  static final DateFormat _dateTimeFormatter =
      DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateFormatter = DateFormat('dd MMM yyyy');

  static String formatTaka(num amount) {
    return '৳ ${_currencyFormatter.format(amount.round())}';
  }

  static String formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '-';
    return _dateTimeFormatter.format(dateTime.toLocal());
  }

  static String formatDate(DateTime? dateTime) {
    if (dateTime == null) return AdminStrings.noExpiry;
    return _dateFormatter.format(dateTime.toLocal());
  }

  static String planDisplayName(String plan) {
    switch (plan) {
      case 'free':
        return AdminStrings.planFree;
      case 'monthly':
        return AdminStrings.planMonthly;
      case 'yearly':
        return AdminStrings.planYearly;
      case 'lifetime':
        return AdminStrings.planLifetime;
      case 'all':
        return AdminStrings.planAll;
      default:
        return plan;
    }
  }
}

class AdminService {
  AdminService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firestore.collection('users');
  CollectionReference<Map<String, dynamic>> get _shopsRef =>
      _firestore.collection('shops');
  CollectionReference<Map<String, dynamic>> get _paymentsRef =>
      _firestore.collection('payment_requests');
  CollectionReference<Map<String, dynamic>> get _ticketsRef =>
      _firestore.collection('tickets');
  CollectionReference<Map<String, dynamic>> get _promosRef =>
      _firestore.collection('subscription_promos');
  CollectionReference<Map<String, dynamic>> get _notificationsRef =>
      _firestore.collection('admin_notifications');
  DocumentReference<Map<String, dynamic>> get _newUserPromoRef =>
      _firestore.collection('settings').doc('new_user_promo');
  CollectionReference<Map<String, dynamic>> get _welcomeRedemptionsRef =>
      _firestore.collection('welcome_promo_redemptions');

  String? get currentAdminEmail => _auth.currentUser?.email;

  static bool isPermissionDenied(Object error) {
    return error is FirebaseException && error.code == 'permission-denied';
  }

  Future<bool> verifyAdminClaim() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    if (SubscriptionConfig.isSuperAdminEmail(user.email)) return true;
    try {
      final tokenResult = await user.getIdTokenResult(true);
      if (tokenResult.claims?['admin'] == true) return true;
      final userDoc = await _usersRef.doc(user.uid).get();
      return userDoc.data()?['role'] == 'super_admin';
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<DashboardStats> fetchDashboardStats() async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final startOfNextMonth = DateTime(now.year, now.month + 1, 1);

    int totalUsers = 0;
    int freeUsers = 0;
    int monthlyActiveUsers = 0;
    int yearlyActiveUsers = 0;
    int lifetimeUsers = 0;
    int blockedUsers = 0;
    int pendingPayments = 0;
    int openTickets = 0;
    int activePromoCodes = 0;
    double totalRevenue = 0.0;
    int totalApprovedPayments = 0;
    double monthlyRevenue = 0.0;

    try {
      final usersSnapshot = await _usersRef.get();
      for (final doc in usersSnapshot.docs) {
        final user = CafeUserModel.fromDoc(doc);
        if (user.isSuperAdmin) continue;
        totalUsers++;
        if (user.blocked) blockedUsers++;

        if (user.plan == 'lifetime') {
          lifetimeUsers++;
        } else if (user.plan == 'monthly' && user.isProActive) {
          monthlyActiveUsers++;
        } else if (user.plan == 'yearly' && user.isProActive) {
          yearlyActiveUsers++;
        } else {
          freeUsers++;
        }
      }
    } catch (_) {}

    try {
      final paymentsSnapshot = await _paymentsRef.get();
      for (final doc in paymentsSnapshot.docs) {
        final payment = CafePaymentModel.fromDoc(doc);
        if (payment.status == 'pending') {
          pendingPayments++;
        } else if (payment.status == 'approved') {
          totalRevenue += payment.amount.toDouble();
          totalApprovedPayments++;
          final dt = payment.reviewedAt ?? payment.createdAt;
          if (dt != null &&
              !dt.isBefore(startOfMonth) &&
              dt.isBefore(startOfNextMonth)) {
            monthlyRevenue += payment.amount.toDouble();
          }
        }
      }
    } catch (_) {}

    try {
      final ticketsSnapshot = await _ticketsRef.get();
      for (final doc in ticketsSnapshot.docs) {
        if (doc.data()['status'] == 'open') {
          openTickets++;
        }
      }
    } catch (_) {}

    try {
      final promosSnapshot = await _promosRef.get();
      for (final doc in promosSnapshot.docs) {
        final promo = SubscriptionPromoModel.fromDoc(doc);
        if (promo.isUsable) activePromoCodes++;
      }
    } catch (_) {}

    return DashboardStats(
      totalUsers: totalUsers,
      freeUsers: freeUsers,
      monthlyActiveUsers: monthlyActiveUsers,
      yearlyActiveUsers: yearlyActiveUsers,
      lifetimeUsers: lifetimeUsers,
      blockedUsers: blockedUsers,
      pendingPayments: pendingPayments,
      openTickets: openTickets,
      activePromoCodes: activePromoCodes,
      totalRevenue: totalRevenue,
      monthlyRevenue: monthlyRevenue,
      totalApprovedPayments: totalApprovedPayments,
    );
  }

  // ── USERS MANAGEMENT ────────────────────────────────────────────────────────

  Stream<List<CafeUserModel>> watchAllUsers() {
    return _usersRef.snapshots().map((snap) {
      final users = snap.docs
          .map(CafeUserModel.fromDoc)
          .where((u) => !u.isSuperAdmin)
          .toList();
      users.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return users;
    });
  }

  Future<CafeUserModel?> findUserByExactEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return null;
    final snapshot =
        await _usersRef.where('email', isEqualTo: trimmed).limit(1).get();
    if (snapshot.docs.isEmpty) return null;
    return CafeUserModel.fromDoc(snapshot.docs.first);
  }

  Future<void> setUserBlocked(String uid, bool blocked) async {
    await _usersRef.doc(uid).update({'blocked': blocked});
  }

  Future<void> deleteUser(String uid) async {
    final batch = _firestore.batch();
    batch.delete(_usersRef.doc(uid));
    batch.delete(_shopsRef.doc(uid));
    await batch.commit();
  }

  // ── PAYMENTS MANAGEMENT ─────────────────────────────────────────────────────

  Stream<List<CafePaymentModel>> watchPaymentsByStatus(String status) {
    return _paymentsRef
        .where('status', isEqualTo: status)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((doc) => CafePaymentModel.fromDoc(doc)).toList();
      list.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  Future<void> approvePayment(CafePaymentModel payment) async {
    final adminUser = _auth.currentUser;
    if (adminUser == null) {
      throw FirebaseAuthException(
        code: 'unauthenticated',
        message: AdminStrings.permissionDenied,
      );
    }

    final plan = SubscriptionConfig.getPlanById(payment.plan);
    if (plan == null) {
      throw Exception('অবৈধ প্ল্যান: ${payment.plan}');
    }

    final reqRef = _paymentsRef.doc(payment.requestId);
    final userRef = _usersRef.doc(payment.uid);
    final shopRef = _shopsRef.doc(payment.shopId);

    final now = DateTime.now();
    final adminEmail = adminUser.email ?? SubscriptionConfig.superAdminEmail;

    await _firestore.runTransaction((tx) async {
      final reqSnap = await tx.get(reqRef);
      if (!reqSnap.exists || reqSnap.data()?['status'] != 'pending') {
        throw AdminAlreadyReviewedException();
      }

      final userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        throw Exception(AdminStrings.userNotFound);
      }

      DateTime baseDate = now;
      final userData = userSnap.data();
      if (userData != null) {
        final existingSub = SubscriptionModel.fromMap(
          userData['subscription'] is Map<String, dynamic>
              ? userData['subscription'] as Map<String, dynamic>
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
        lastRequestId: payment.requestId,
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

  Future<void> rejectPayment(
    CafePaymentModel payment, {
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw ArgumentError(AdminStrings.rejectReasonRequired);
    }

    final adminUser = _auth.currentUser;
    if (adminUser == null) {
      throw FirebaseAuthException(
        code: 'unauthenticated',
        message: AdminStrings.permissionDenied,
      );
    }

    final reqRef = _paymentsRef.doc(payment.requestId);
    await _firestore.runTransaction((tx) async {
      final freshPayment = await tx.get(reqRef);
      final reqData = freshPayment.data();
      if (!freshPayment.exists || reqData == null || reqData['status'] != 'pending') {
        throw AdminAlreadyReviewedException();
      }

      final promoId = (reqData['promoId'] as String?)?.trim();
      final uid = (reqData['uid'] ?? payment.uid).toString();
      DocumentReference<Map<String, dynamic>>? promoRef;
      DocumentReference<Map<String, dynamic>>? redemptionRef;
      DocumentSnapshot<Map<String, dynamic>>? promoSnap;
      if (promoId != null && promoId.isNotEmpty && uid.isNotEmpty) {
        promoRef = _promosRef.doc(promoId);
        redemptionRef = promoRef.collection('redemptions').doc(uid);
        promoSnap = await tx.get(promoRef);
      }

      tx.update(reqRef, {
        'status': 'rejected',
        'rejectReason': trimmedReason,
        'reviewedBy': adminUser.email ?? adminUser.uid,
        'reviewedAt': DateTime.now().toIso8601String(),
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

  // ── SUPPORT TICKETS ─────────────────────────────────────────────────────────

  Stream<List<CafeTicketModel>> ticketsStream(String status) {
    return _ticketsRef.snapshots().map((snap) {
      final list = snap.docs
          .map(CafeTicketModel.fromDoc)
          .where((t) => t.status == status)
          .toList();
      list.sort((a, b) {
        final aDate = a.lastMessageAt ?? a.createdAt ?? DateTime(2000);
        final bDate = b.lastMessageAt ?? b.createdAt ?? DateTime(2000);
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  Stream<List<CafeTicketMessageModel>> ticketMessagesStream(String ticketId) {
    return _ticketsRef
        .doc(ticketId)
        .collection('messages')
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(CafeTicketMessageModel.fromDoc).toList();
      list.sort((a, b) {
        if (a.createdAt == null && b.createdAt == null) return 0;
        if (a.createdAt == null) return 1;
        if (b.createdAt == null) return -1;
        return a.createdAt!.compareTo(b.createdAt!);
      });
      return list;
    });
  }

  Future<void> sendTicketReply({
    required String ticketId,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError(AdminStrings.replyEmpty);
    }
    if (trimmed.length > 2000) {
      throw ArgumentError(AdminStrings.replyTooLong);
    }

    final adminUid = _auth.currentUser?.uid;
    if (adminUid == null) {
      throw FirebaseAuthException(
        code: 'unauthenticated',
        message: AdminStrings.permissionDenied,
      );
    }

    final ticketRef = _ticketsRef.doc(ticketId);
    final messageRef = ticketRef.collection('messages').doc();

    await messageRef.set({
      'senderId': adminUid,
      'senderRole': 'admin',
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ticketRef.update({
      'status': 'answered',
      'lastMessage': trimmed,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> closeTicket(String ticketId) async {
    await _ticketsRef.doc(ticketId).update({'status': 'closed'});
  }

  Future<void> reopenTicket(String ticketId) async {
    await _ticketsRef.doc(ticketId).update({'status': 'open'});
  }

  // ── SUBSCRIPTION PAYMENT PROMO CODES ────────────────────────────────────────

  Stream<List<SubscriptionPromoModel>> watchSubscriptionPromos() {
    return _promosRef.snapshots().map((snap) {
      final list = snap.docs.map(SubscriptionPromoModel.fromDoc).toList();
      list.sort((a, b) {
        final aDate = a.createdAt ?? DateTime(2000);
        final bDate = b.createdAt ?? DateTime(2000);
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  Future<void> saveSubscriptionPromo(SubscriptionPromoModel promo) async {
    final normalizedCode = promo.code.trim().toUpperCase();
    final existing = await _promosRef
        .where('code', isEqualTo: normalizedCode)
        .get();
    final hasDuplicate = existing.docs.any((doc) => doc.id != promo.id);
    if (hasDuplicate) {
      throw Exception(
        'এই প্রোমো কোডটি ($normalizedCode) ইতিমধ্যেই আছে। অনুগ্রহ করে অন্য কোড দিন।',
      );
    }

    await _promosRef
        .doc(promo.id)
        .set(promo.toMap(), SetOptions(merge: true));
  }

  Future<void> toggleSubscriptionPromo(String id, bool isActive) async {
    await _promosRef.doc(id).update({'isActive': isActive});
  }

  Future<void> deleteSubscriptionPromo(String id) async {
    await _promosRef.doc(id).delete();
  }

  // ── NEW USER CAFE100 AUTO PROMO SETTING ─────────────────────────────────────

  Stream<NewUserPromoConfigModel> watchNewUserPromoConfig() {
    return _newUserPromoRef.snapshots().asyncMap((doc) async {
      int totalRedemptions = 0;
      try {
        final redSnap = await _welcomeRedemptionsRef.get();
        totalRedemptions = redSnap.docs.length;
      } catch (_) {}
      return NewUserPromoConfigModel.fromDoc(
        doc,
        totalRedemptions: totalRedemptions,
      );
    });
  }

  Future<void> setNewUserPromoEnabled(bool enabled) async {
    final adminEmail = _auth.currentUser?.email ?? SubscriptionConfig.superAdminEmail;
    await _newUserPromoRef.set({
      'enabled': enabled,
      'code': SubscriptionConfig.newUserPromoCode,
      'durationDays': SubscriptionConfig.newUserPromoDurationDays,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': adminEmail,
    }, SetOptions(merge: true));
  }

  // ── PUSH NOTIFICATION CHANNEL ───────────────────────────────────────────────

  Stream<List<AdminNotificationModel>> watchAdminNotifications() {
    return _notificationsRef.snapshots().map((snap) {
      final list = snap.docs.map(AdminNotificationModel.fromDoc).toList();
      list.sort((a, b) {
        final aDate = a.pushedAt ?? a.createdAt ?? DateTime(2000);
        final bDate = b.pushedAt ?? b.createdAt ?? DateTime(2000);
        return bDate.compareTo(aDate);
      });
      return list;
    });
  }

  Future<void> pushAdminNotification({
    required String id,
    required String title,
    required String message,
    String type = 'promo',
    String? promoCode,
    String targetAudience = 'all',
    bool isActive = true,
  }) async {
    final adminEmail = _auth.currentUser?.email ?? SubscriptionConfig.superAdminEmail;
    final model = AdminNotificationModel(
      id: id,
      title: title,
      message: message,
      type: type,
      promoCode: promoCode,
      targetAudience: targetAudience,
      isActive: isActive,
      pushCount: 1,
      createdBy: adminEmail,
    );
    await _notificationsRef.doc(id).set(model.toCreateMap(adminEmail: adminEmail));
  }

  Future<void> repushAdminNotification(
    AdminNotificationModel notification, {
    String? updatedTitle,
    String? updatedMessage,
    String? updatedPromoCode,
    String? updatedTargetAudience,
  }) async {
    final cleanPromo = (updatedPromoCode ?? notification.promoCode)?.trim().toUpperCase();
    final updates = <String, dynamic>{
      'isActive': true,
      'pushedAt': FieldValue.serverTimestamp(),
      'pushCount': FieldValue.increment(1),
      if (updatedTitle != null && updatedTitle.trim().isNotEmpty)
        'title': updatedTitle.trim(),
      if (updatedMessage != null && updatedMessage.trim().isNotEmpty)
        'message': updatedMessage.trim(),
      if (updatedTargetAudience != null)
        'targetAudience': updatedTargetAudience,
    };
    if (cleanPromo != null && cleanPromo.isNotEmpty) {
      updates['promoCode'] = cleanPromo;
    } else if (updatedPromoCode != null) {
      updates['promoCode'] = FieldValue.delete();
    }
    await _notificationsRef.doc(notification.id).update(updates);
  }

  Future<void> toggleAdminNotificationActive(String id, bool isActive) async {
    await _notificationsRef.doc(id).update({'isActive': isActive});
  }

  Future<void> deleteAdminNotification(String id) async {
    await _notificationsRef.doc(id).delete();
  }
}
