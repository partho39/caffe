import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../services/billing/billing_service.dart';
import '../../services/image_upload_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../services/utils/image_processor.dart';
import '../../shared/widgets/cached_image_widget.dart';
import '../../shared/widgets/pro_feature_gate.dart';
import 'subscription_screen.dart';
import 'legal_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _logoUrlController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final ImageUploadService _imageUploadService = ImageUploadService();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;

  // Email Change
  String _currentEmail = '';
  final TextEditingController _newEmailController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _emailSaving = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _currentEmail = FirebaseAuth.instance.currentUser?.email ?? '';
    _logoUrlController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadSettings() async {
    String name = await ShopSettingsService.getShopName();
    String address = await ShopSettingsService.getShopAddress();
    String phone = await ShopSettingsService.getShopPhone();
    String logoUrl = await ShopSettingsService.getShopLogoUrl();

    if (!mounted) return;
    setState(() {
      _nameController.text = name;
      _addressController.text = address;
      _phoneController.text = phone;
      _logoUrlController.text = logoUrl;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    if (_nameController.text.trim().isEmpty) {
      _showSnack('শপের নাম খালি রাখা যাবে না!', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ShopSettingsService.saveShopName(_nameController.text);
      await ShopSettingsService.saveShopAddress(_addressController.text);
      await ShopSettingsService.saveShopPhone(_phoneController.text);
      if (BillingService().isProActive) {
        await ShopSettingsService.saveShopLogoUrl(_logoUrlController.text);
      }

      if (mounted) {
        _showSnack('Shop Profile সফলভাবে আপডেট হয়েছে!');
      }
    } catch (e) {
      if (mounted) {
        _showSnack('আপডেট করতে সমস্যা হয়েছে: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickAndUploadLogoFromGallery() async {
    if (!BillingService().isProActive) {
      ProFeatureGate.showUpgradeDialog(
        context,
        title: 'কাস্টম শপ লোগো (প্রো ফিচার)',
        message: 'গ্যালারি থেকে নিজের শপের লোগো আপলোড করতে প্রো প্ল্যানে আপগ্রেড করুন।',
      );
      return;
    }

    try {
      final XFile? pickedFile =
          await _imagePicker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;

      if (mounted) {
        setState(() => _isUploadingLogo = true);
        _showSnack('লোগো আপলোড হচ্ছে...');
      }

      final bytes = await pickedFile.readAsBytes();
      final optimizedBytes = await processAndOptimizeImage(bytes);
      final cafeId = FirebaseAuth.instance.currentUser?.uid ?? 'default_shop';
      final result =
          await _imageUploadService.uploadMenuImage(optimizedBytes, cafeId);

      await ShopSettingsService.saveShopLogoUrl(result.url);

      if (mounted) {
        setState(() {
          _logoUrlController.text = result.url;
        });
        _showSnack('শপ লোগো সফলভাবে আপলোড হয়েছে!');
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = 'লোগো আপলোড ব্যর্থ হয়েছে';
        if (e is TooLargeException || e.toString().contains('বড়')) {
          errorMsg = 'ছবি অনেক বড়';
        } else if (e is NetworkException || e.toString().contains('ইন্টারনেট')) {
          errorMsg = 'ইন্টারনেট সংযোগ পরীক্ষা করুন';
        }
        _showSnack(errorMsg, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isUploadingLogo = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _logoUrlController.dispose();
    _newEmailController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _changeEmail() async {
    final newEmail = _newEmailController.text.trim();
    final password = _confirmPasswordController.text;

    if (newEmail.isEmpty || !newEmail.contains('@')) {
      _showSnack('সঠিক ইমেল ঠিকানা দিন।', isError: true);
      return;
    }
    if (password.isEmpty) {
      _showSnack('বর্তমান পাসওয়ার্ড দিন।', isError: true);
      return;
    }
    if (newEmail == _currentEmail) {
      _showSnack('নতুন ইমেল বর্তমান ইমেলের মতোই আছে।', isError: true);
      return;
    }

    setState(() => _emailSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Not logged in');

      final credential = EmailAuthProvider.credential(
        email: _currentEmail,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      await user.verifyBeforeUpdateEmail(newEmail);

      if (mounted) {
        _newEmailController.clear();
        _confirmPasswordController.clear();
        _showSnack(
          '✅ "$newEmail" ঠিকানায় একটি ভেরিফিকেশন লিঙ্ক পাঠানো হয়েছে। লিঙ্কে ক্লিক করলে ইমেল পরিবর্তন হবে।',
          isError: false,
          duration: 6,
        );
      }
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          msg = 'পাসওয়ার্ড ভুল হয়েছে।';
          break;
        case 'email-already-in-use':
          msg = 'এই ইমেল অন্য অ্যাকাউন্টে ব্যবহার হচ্ছে।';
          break;
        case 'invalid-email':
          msg = 'ইমেল ঠিকানাটি সঠিক নয়।';
          break;
        case 'requires-recent-login':
          msg = 'নিরাপত্তার জন্য আবার লগইন করে চেষ্টা করুন।';
          break;
        default:
          msg = e.message ?? 'কিছু একটা ভুল হয়েছে।';
      }
      if (mounted) _showSnack(msg, isError: true);
    } catch (e) {
      if (mounted) _showSnack('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _emailSaving = false);
    }
  }

  void _showSnack(String msg, {bool isError = false, int duration = 4}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        duration: Duration(seconds: duration),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildProfileHeaderCard() {
    final isPro = BillingService().isProActive;
    final logoUrl = _logoUrlController.text.trim();
    final shopName =
        _nameController.text.trim().isEmpty ? 'Coffee Shop' : _nameController.text.trim();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3E2D25), Color(0xFF5D463B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrown.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _isUploadingLogo ? null : _pickAndUploadLogoFromGallery,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.accentGold, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _isUploadingLogo
                      ? const Center(
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : (logoUrl.isNotEmpty
                          ? CachedImageWidget(
                              imageUrl: logoUrl,
                              width: 64,
                              height: 64,
                              borderRadius: BorderRadius.circular(14),
                            )
                          : const Icon(Icons.storefront_rounded,
                              color: AppTheme.primaryBrown, size: 32)),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(Icons.photo_library_rounded,
                        size: 13, color: AppTheme.textDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _currentEmail.isEmpty ? 'Administrator' : _currentEmail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                    );
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPro
                          ? AppTheme.accentGold
                          : Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPro ? Icons.workspace_premium : Icons.star_border_rounded,
                          size: 14,
                          color: isPro ? AppTheme.textDark : Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isPro ? 'PRO PLAN ACTIVE' : 'FREE PLAN • Upgrade',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isPro ? AppTheme.textDark : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopSettingsCard() {
    final isPro = BillingService().isProActive;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.store_outlined, color: AppTheme.primaryBrown, size: 22),
              SizedBox(width: 8),
              Text(
                'Shop Information',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'রিসিট, QR কার্ড ও ড্যাশবোর্ডে আপনার শপের তথ্য প্রদর্শিত হবে।',
            style: TextStyle(color: AppTheme.lightBrown, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _nameController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Shop Name *',
              prefixIcon: Icon(Icons.business, color: AppTheme.lightBrown),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _addressController,
            decoration: const InputDecoration(
              labelText: 'Shop Address',
              prefixIcon: Icon(Icons.location_on_outlined, color: AppTheme.lightBrown),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Contact Phone',
              prefixIcon: Icon(Icons.phone_outlined, color: AppTheme.lightBrown),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _logoUrlController,
            readOnly: !isPro,
            onTap: () {
              if (!isPro) {
                ProFeatureGate.showUpgradeDialog(
                  context,
                  title: 'কাস্টম শপ লোগো (প্রো ফিচার)',
                  message: 'নিজের শপের লোগো ব্যবহার করতে প্রো প্ল্যানে আপগ্রেড করুন।',
                );
              }
            },
            decoration: InputDecoration(
              labelText: 'Shop Logo URL (Pro)',
              hintText: 'https://pub-xxxx.r2.dev/logo.png',
              prefixIcon: const Icon(Icons.image_outlined, color: AppTheme.lightBrown),
              suffixIcon: isPro
                  ? null
                  : const Icon(Icons.lock_outline, color: AppTheme.accentGold),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _isUploadingLogo ? null : _pickAndUploadLogoFromGallery,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryBrown,
                  side: BorderSide(color: AppTheme.primaryBrown.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: _isUploadingLogo
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(
                  _isUploadingLogo ? 'আপলোড হচ্ছে...' : 'গ্যালারি থেকে লোগো আপলোড',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              if (_logoUrlController.text.trim().isNotEmpty && isPro)
                TextButton.icon(
                  onPressed: _isUploadingLogo
                      ? null
                      : () {
                          setState(() => _logoUrlController.clear());
                        },
                  icon: const Icon(Icons.delete_outline,
                      size: 17, color: AppTheme.errorRed),
                  label: const Text(
                    'লোগো সরান',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.errorRed),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveSettings,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _isSaving ? 'Saving...' : 'Save Shop Settings',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickLinksCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.accentGold.withValues(alpha: 0.2),
              child: const Icon(Icons.workspace_premium, color: AppTheme.primaryBrown),
            ),
            title: const Text(
              'Pro Subscription & Billing',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: Text(
              BillingService().isProActive
                  ? 'আপনার প্রো প্ল্যান চালু আছে'
                  : 'ফ্রি প্ল্যান চলছে — প্রোতে আপগ্রেড করুন',
              style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown),
            ),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
              );
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.primaryBrown.withValues(alpha: 0.1),
              child: const Icon(Icons.privacy_tip_outlined, color: AppTheme.primaryBrown),
            ),
            title: const Text(
              'Privacy Policy, Terms & Data Deletion',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
            ),
            subtitle: const Text(
              'আইনি নীতিমালা ও ডাটা সুরক্ষা',
              style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
            ),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LegalScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEmailChangeCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.security_rounded, color: AppTheme.primaryBrown, size: 22),
              SizedBox(width: 8),
              Text(
                'অ্যাকাউন্ট ও ইমেল পরিবর্তন',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'বর্তমান ইমেল: $_currentEmail',
            style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13),
          ),
          const SizedBox(height: 2),
          const Text(
            'নতুন ইমেলে একটি ভেরিফিকেশন লিঙ্ক পাঠানো হবে।',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _newEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'নতুন ইমেল',
              prefixIcon: Icon(Icons.alternate_email, color: AppTheme.lightBrown),
              hintText: 'example@email.com',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirmPasswordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'বর্তমান পাসওয়ার্ড (নিশ্চিত করতে)',
              prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.lightBrown),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AppTheme.lightBrown,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _emailSaving ? null : _changeEmail,
              icon: _emailSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _emailSaving ? 'পাঠানো হচ্ছে...' : 'ভেরিফিকেশন লিঙ্ক পাঠাও',
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileHeaderCard(),
              const SizedBox(height: 18),
              _buildShopSettingsCard(),
              const SizedBox(height: 18),
              _buildQuickLinksCard(),
              const SizedBox(height: 18),
              _buildEmailChangeCard(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
