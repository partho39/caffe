import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/config/subscription_config.dart';
import '../../features/admin/admin_strings.dart';
import '../../models/user_model.dart';
import '../billing/billing_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserModel?> signInWithEmailAndPassword(
      String email, String password) async {
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      if (credential.user != null) {
        final cafeUserDoc = await _firestore
            .collection('cafe_users')
            .doc(credential.user!.uid)
            .get();
        if (cafeUserDoc.exists && cafeUserDoc.data()?['blocked'] == true) {
          await _auth.signOut();
          throw Exception(AdminStrings.accountBlockedMessage);
        }

        DocumentSnapshot doc = await _firestore
            .collection('users')
            .doc(credential.user!.uid)
            .get();

        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;
          if (data['blocked'] == true &&
              !SubscriptionConfig.isSuperAdminEmail(email)) {
            await _auth.signOut();
            throw Exception(AdminStrings.accountBlockedMessage);
          }
          // Ensure super admin role is correct if email matches
          if (SubscriptionConfig.isSuperAdminEmail(email) && data['role'] != 'super_admin') {
            await _firestore.collection('users').doc(credential.user!.uid).update({'role': 'super_admin'});
            data['role'] = 'super_admin';
          }
          return UserModel.fromMap(data);
        } else {
          UserModel newUser = UserModel(
            uid: credential.user!.uid,
            email: credential.user!.email ?? email,
            name: SubscriptionConfig.isSuperAdminEmail(email) ? 'Super Admin' : 'Admin User',
            role: SubscriptionConfig.isSuperAdminEmail(email) ? 'super_admin' : 'admin',
            createdAt: DateTime.now(),
          );
          await _firestore
              .collection('users')
              .doc(credential.user!.uid)
              .set(newUser.toMap());
          return newUser;
        }
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  Future<UserModel?> registerWithEmailAndPassword(
    String email,
    String password,
    String name, {
    String? promoCode,
  }) async {
    try {
      final cleanPromo = promoCode?.trim().toUpperCase() ?? '';
      final isSuperAdmin = SubscriptionConfig.isSuperAdminEmail(email);
      final offerEnabled = !isSuperAdmin &&
          await BillingService.fetchNewUserOfferEnabled(firestore: _firestore);

      if (cleanPromo.isNotEmpty &&
          cleanPromo != SubscriptionConfig.newUserPromoCode) {
        throw Exception(
          'রেজিস্ট্রেশনের সময় শুধুমাত্র ${SubscriptionConfig.newUserPromoCode} কোড ব্যবহার করা যায়।',
        );
      }
      if (cleanPromo == SubscriptionConfig.newUserPromoCode && !offerEnabled) {
        throw Exception(
          '${SubscriptionConfig.newUserPromoCode} নতুন অ্যাকাউন্ট অফারটি বর্তমানে বন্ধ আছে।',
        );
      }

      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      if (credential.user != null) {
        UserModel newUser = UserModel(
          uid: credential.user!.uid,
          email: credential.user!.email ?? email,
          name: name.trim(),
          role: isSuperAdmin ? 'super_admin' : 'admin',
          createdAt: DateTime.now(),
          welcomePromoEligible: offerEnabled,
          welcomePromoUsed: false,
        );
        await _firestore
            .collection('users')
            .doc(credential.user!.uid)
            .set(newUser.toMap());

        if (cleanPromo == SubscriptionConfig.newUserPromoCode && offerEnabled) {
          await BillingService().activateNewUserWelcomePromo();
        }
        return newUser;
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> deleteAccount() async {
    User? user = _auth.currentUser;
    if (user != null) {
      await _firestore.collection('users').doc(user.uid).delete();
      await user.delete();
    }
  }

  Future<UserModel?> getCurrentUserData() async {
    User? user = _auth.currentUser;
    if (user != null) {
      DocumentSnapshot doc =
          await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>);
      }
    }
    return null;
  }
}
