import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../services/settings/shop_settings_service.dart';

class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key});

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  String _privacyUrl = '';
  String _deletionUrl = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUrls();
  }

  Future<void> _loadUrls() async {
    String privacy = await ShopSettingsService.getPrivacyPolicyUrl();
    String deletion = await ShopSettingsService.getDataDeletionUrl();
    setState(() {
      _privacyUrl = privacy;
      _deletionUrl = deletion;
      _isLoading = false;
    });
  }

  Future<void> _launchUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch $urlString')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Privacy Policy & Terms'), backgroundColor: AppTheme.primaryBrown, foregroundColor: Colors.white),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy, Terms & Data Deletion'),
        backgroundColor: AppTheme.primaryBrown,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 700),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Privacy Policy',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryBrown),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Caffee POS app collects and securely processes shop management data, orders, inventory, and customer loyalty records solely for café operation and analytics.',
                  style: TextStyle(color: AppTheme.textDark, height: 1.5),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _launchUrl(_privacyUrl),
                  child: Text(
                    'Read Full Privacy Policy Online: $_privacyUrl',
                    style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Terms of Service',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryBrown),
                ),
                const SizedBox(height: 8),
                const Text(
                  'By using this application, you agree to maintain credential confidentiality and use the POS system in compliance with local business regulations.',
                  style: TextStyle(color: AppTheme.textDark, height: 1.5),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Account & Data Deletion Request',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.errorRed),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You can request complete deletion of your account and associated shop data by visiting our data deletion portal link below:',
                  style: TextStyle(color: AppTheme.textDark, height: 1.5),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _launchUrl(_deletionUrl),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text('Open Data Deletion Web Page (${_deletionUrl})'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBrown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
