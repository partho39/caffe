import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ShopSettingsService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static String get _shopId => _auth.currentUser?.uid ?? 'default_shop';

  // Get Shop Name
  static Future<String> getShopName() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final name = doc.data()!['shopName'] as String?;
        if (name != null && name.isNotEmpty) return name;
      }
    } catch (e) {
      // Fallback to local
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('shop_name_$shopId') ?? 'Caffee';
  }

  // Save Shop Name
  static Future<void> saveShopName(String name) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('shop_name_$shopId', name.trim());
    await _firestore.collection('shops').doc(shopId).set({
      'shopName': name.trim(),
    }, SetOptions(merge: true));
  }

  // Get Shop Address
  static Future<String> getShopAddress() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final address = doc.data()!['shopAddress'] as String?;
        if (address != null && address.isNotEmpty) return address;
      }
    } catch (e) {
      // Fallback
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('shop_address_$shopId') ?? '123 Coffee Street, Dhaka';
  }

  // Save Shop Address
  static Future<void> saveShopAddress(String address) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('shop_address_$shopId', address.trim());
    await _firestore.collection('shops').doc(shopId).set({
      'shopAddress': address.trim(),
    }, SetOptions(merge: true));
  }

  // Get Shop Phone
  static Future<String> getShopPhone() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final phone = doc.data()!['shopPhone'] as String?;
        if (phone != null && phone.isNotEmpty) return phone;
      }
    } catch (e) {
      // Fallback
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('shop_phone_$shopId') ?? '+880 1234 567890';
  }

  // Save Shop Phone
  static Future<void> saveShopPhone(String phone) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('shop_phone_$shopId', phone.trim());
    await _firestore.collection('shops').doc(shopId).set({
      'shopPhone': phone.trim(),
    }, SetOptions(merge: true));
  }

  static Future<String> getPrivacyPolicyUrl() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final url = doc.data()!['privacyPolicyUrl'] as String?;
        if (url != null && url.isNotEmpty) return url;
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('privacy_url_$shopId') ?? 'https://example.com/privacy';
  }

  static Future<void> savePrivacyPolicyUrl(String url) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('privacy_url_$shopId', url.trim());
    await _firestore.collection('shops').doc(shopId).set({
      'privacyPolicyUrl': url.trim(),
    }, SetOptions(merge: true));
  }

  static Future<String> getDataDeletionUrl() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final url = doc.data()!['dataDeletionUrl'] as String?;
        if (url != null && url.isNotEmpty) return url;
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('deletion_url_$shopId') ?? 'https://example.com/delete-data';
  }

  static Future<void> saveDataDeletionUrl(String url) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('deletion_url_$shopId', url.trim());
    await _firestore.collection('shops').doc(shopId).set({
      'dataDeletionUrl': url.trim(),
    }, SetOptions(merge: true));
  }
}
