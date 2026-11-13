import 'package:shared_preferences/shared_preferences.dart';

class ShopSettingsService {
  static const String _keyShopName = 'shop_name';
  static const String _keyShopAddress = 'shop_address';
  static const String _keyShopPhone = 'shop_phone';

  // Get Shop Name
  static Future<String> getShopName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyShopName) ?? 'Coffee Shop Manager';
  }

  // Save Shop Name
  static Future<void> saveShopName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyShopName, name.trim());
  }

  // Get Shop Address
  static Future<String> getShopAddress() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyShopAddress) ?? '123 Coffee Street, Dhaka';
  }

  // Save Shop Address
  static Future<void> saveShopAddress(String address) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyShopAddress, address.trim());
  }

  // Get Shop Phone
  static Future<String> getShopPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyShopPhone) ?? '+880 1234 567890';
  }

  // Save Shop Phone
  static Future<void> saveShopPhone(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyShopPhone, phone.trim());
  }
}
