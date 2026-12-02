import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppVersionInfo {
  final String currentVersion;
  final String latestVersion;
  final String minVersion;
  final String updateUrl;
  final String updateMessage;
  final bool forceUpdate;
  final bool hasUpdate;

  AppVersionInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.minVersion,
    required this.updateUrl,
    required this.updateMessage,
    required this.forceUpdate,
    required this.hasUpdate,
  });
}

class AppVersionService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static Future<AppVersionInfo?> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version; // e.g. "1.0.0"

      final doc = await _firestore.collection('settings').doc('app_version').get();
      if (!doc.exists) {
        return null;
      }

      final data = doc.data()!;
      final latestVersion = data['latestVersion'] ?? currentVersion;
      final minVersion = data['minVersion'] ?? currentVersion;
      final updateUrl = data['updateUrl'] ?? 'https://coffeeshop-2aa.pages.dev';
      final updateMessage = data['updateMessage'] ?? 'একটি নতুন আপডেট উপলব্ধ রয়েছে। দয়া করে অ্যাপটি আপডেট করুন।';
      
      // Check if current version is less than minVersion or latestVersion
      final bool belowMin = _isVersionGreater(minVersion, currentVersion);
      final bool hasUpdate = _isVersionGreater(latestVersion, currentVersion);
      final bool forceUpdate = (data['forceUpdate'] ?? false) || belowMin;

      return AppVersionInfo(
        currentVersion: currentVersion,
        latestVersion: latestVersion,
        minVersion: minVersion,
        updateUrl: updateUrl,
        updateMessage: updateMessage,
        forceUpdate: forceUpdate,
        hasUpdate: hasUpdate || belowMin,
      );
    } catch (e) {
      return null;
    }
  }

  static bool _isVersionGreater(String remote, String current) {
    try {
      List<int> remoteParts = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      List<int> currentParts = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();

      for (int i = 0; i < remoteParts.length; i++) {
        int r = i < remoteParts.length ? remoteParts[i] : 0;
        int c = i < currentParts.length ? currentParts[i] : 0;
        if (r > c) return true;
        if (r < c) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
