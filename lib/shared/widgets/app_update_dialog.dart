import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/settings/app_version_service.dart';
import '../../core/theme/app_theme.dart';

class AppUpdateChecker {
  static Future<void> checkAndShowUpdate(BuildContext context, {bool silentIfNoUpdate = true}) async {
    try {
      final info = await AppVersionService.checkForUpdate();
      if (info == null || !info.hasUpdate) {
        if (!silentIfNoUpdate && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('অ্যাপটি ইতিমধ্যে আপডেট করা আছে!')),
          );
        }
        return;
      }

      if (context.mounted) {
        showDialog(
          context: context,
          barrierDismissible: !info.forceUpdate,
          builder: (context) => PopScope(
            canPop: !info.forceUpdate,
            child: AlertDialog(
              title: Row(
                children: const [
                  Icon(Icons.system_update, color: AppTheme.primaryBrown),
                  SizedBox(width: 10),
                  Text('নতুন আপডেট উপলব্ধ'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('বর্তমান ভার্সন: ${info.currentVersion}'),
                  Text('নতুন ভার্সন: ${info.latestVersion}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Text(info.updateMessage),
                  if (info.forceUpdate) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'অ্যাপটি ব্যবহার চালিয়ে যেতে এই আপডেটটি বাধ্যতামূলক।',
                      style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
              actions: [
                if (!info.forceUpdate)
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('পরে'),
                  ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBrown,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final uri = Uri.parse(info.updateUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: const Text('এখনই আপডেট করুন'),
                ),
              ],
            ),
          ),
        );
      }
    } catch (_) {}
  }
}
