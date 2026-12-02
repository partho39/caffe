import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';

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
    return prefs.getString('shop_name_$shopId') ?? 'Cafe';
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

  static Future<String> getShopLogoUrl({String? shopId}) async {
    final targetShop = shopId ?? _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(targetShop).get();
      if (doc.exists && doc.data() != null) {
        final url = doc.data()!['logoUrl'] as String?;
        if (url != null) return url;
      }
    } catch (_) {}
    return '';
  }

  static Future<void> saveShopLogoUrl(String url) async {
    final shopId = _shopId;
    await _firestore.collection('shops').doc(shopId).set({
      'logoUrl': url.trim(),
    }, SetOptions(merge: true));
  }

  /// Gets the optional shop-specific custom web ordering domain (e.g. Cloudflare custom domain).
  /// Returns empty string when using the default Cloudflare / live web origin.
  static Future<String> getQrBaseUrl() async {
    final shopId = _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(shopId).get();
      if (doc.exists && doc.data() != null) {
        final raw = doc.data()!['qrBaseUrl'] as String?;
        final normalized = AppConfig.normalizeBaseUrl(raw);
        if (normalized != null) {
          final uri = Uri.tryParse(normalized);
          if (uri != null && !AppConfig.isFirebaseHostingHost(uri.host)) {
            return normalized;
          }
        }
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final local = AppConfig.normalizeBaseUrl(prefs.getString('qr_base_url_$shopId'));
    if (local != null) {
      final uri = Uri.tryParse(local);
      if (uri != null && !AppConfig.isFirebaseHostingHost(uri.host)) {
        return local;
      }
    }
    return '';
  }

  /// Saves (or clears when empty) the custom web ordering base URL for QR generation.
  static Future<void> saveQrBaseUrl(String url) async {
    final shopId = _shopId;
    final trimmed = url.trim();
    final valueToSave = trimmed.isEmpty
        ? ''
        : (AppConfig.normalizeBaseUrl(trimmed) ?? '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('qr_base_url_$shopId', valueToSave);
    await _firestore.collection('shops').doc(shopId).set({
      'qrBaseUrl': valueToSave,
    }, SetOptions(merge: true));
  }

  /// Resolves the effective QR base URL (custom Cloudflare domain -> live Cloudflare web origin -> default Cloudflare Pages URL).
  static Future<String> resolveActiveQrBaseUrl() async {
    final custom = await getQrBaseUrl();
    return AppConfig.resolveWebBaseUrl(customBaseUrl: custom);
  }

  static Future<RoyalRuleSettings> getRoyalSettings({String? shopId}) async {
    final targetShop = shopId ?? _shopId;
    try {
      final doc = await _firestore.collection('shops').doc(targetShop).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data.containsKey('autoRoyalEnabled') ||
            data.containsKey('minOrdersForRoyal') ||
            data.containsKey('minSpentForRoyal')) {
          return RoyalRuleSettings(
            autoRoyalEnabled: data['autoRoyalEnabled'] ?? true,
            minOrdersForRoyal: (data['minOrdersForRoyal'] ?? 5) as int,
            minSpentForRoyal: (data['minSpentForRoyal'] ?? 1000.0).toDouble(),
          );
        }
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return RoyalRuleSettings(
      autoRoyalEnabled: prefs.getBool('auto_royal_enabled_$targetShop') ?? true,
      minOrdersForRoyal: prefs.getInt('min_orders_royal_$targetShop') ?? 5,
      minSpentForRoyal: prefs.getDouble('min_spent_royal_$targetShop') ?? 1000.0,
    );
  }

  static Future<void> saveRoyalSettings(RoyalRuleSettings settings) async {
    final shopId = _shopId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_royal_enabled_$shopId', settings.autoRoyalEnabled);
    await prefs.setInt('min_orders_royal_$shopId', settings.minOrdersForRoyal);
    await prefs.setDouble('min_spent_royal_$shopId', settings.minSpentForRoyal);
    await _firestore.collection('shops').doc(shopId).set({
      'autoRoyalEnabled': settings.autoRoyalEnabled,
      'minOrdersForRoyal': settings.minOrdersForRoyal,
      'minSpentForRoyal': settings.minSpentForRoyal,
    }, SetOptions(merge: true));
  }
}

class RoyalRuleSettings {
  final bool autoRoyalEnabled;
  final int minOrdersForRoyal;
  final double minSpentForRoyal;

  const RoyalRuleSettings({
    this.autoRoyalEnabled = true,
    this.minOrdersForRoyal = 5,
    this.minSpentForRoyal = 1000.0,
  });
}
