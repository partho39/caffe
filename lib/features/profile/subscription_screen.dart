import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/config/subscription_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/payment_request_model.dart';
import '../../services/billing/billing_service.dart';

class SubscriptionScreen extends StatefulWidget {
  final String? initialPromoCode;

  const SubscriptionScreen({super.key, this.initialPromoCode});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final BillingService _billingService = BillingService();
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _trxController = TextEditingController();
  final _promoController = TextEditingController();

  String _selectedPlanId = SubscriptionConfig.yearly.id;
  bool _isSubmitting = false;
  bool _isCheckingPromo = false;
  String? _appliedPromoCode;
  int _promoDiscount = 0;
  String? _promoMessage;
  bool _promoIsError = false;

  @override
  void initState() {
    super.initState();
    _billingService.addListener(_onBillingChanged);
    _billingService.checkSubscriptionStatus();
    final prefill = widget.initialPromoCode?.trim().toUpperCase();
    if (prefill != null && prefill.isNotEmpty) {
      _promoController.text = prefill;
      if (prefill == SubscriptionConfig.newUserPromoCode) {
        _selectedPlanId = SubscriptionConfig.monthly.id;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyPromo();
      });
    }
  }

  void _onBillingChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _billingService.removeListener(_onBillingChanged);
    _phoneController.dispose();
    _trxController.dispose();
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _applyPromo() async {
    final code = _promoController.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() {
        _appliedPromoCode = null;
        _promoDiscount = 0;
        _promoMessage = null;
        _promoIsError = false;
      });
      return;
    }

    if (code == SubscriptionConfig.newUserPromoCode &&
        _selectedPlanId != SubscriptionConfig.monthly.id) {
      setState(() {
        _selectedPlanId = SubscriptionConfig.monthly.id;
      });
    }

    setState(() {
      _isCheckingPromo = true;
      _promoMessage = null;
    });
    try {
      final res = await _billingService.validateSubscriptionPromo(
        code: code,
        planId: _selectedPlanId,
      );
      if (!mounted) return;
      setState(() {
        _appliedPromoCode = res.code;
        _promoDiscount = res.discountAmount;
        _promoMessage = res.code == SubscriptionConfig.newUserPromoCode
            ? 'নতুন অ্যাকাউন্ট অফার প্রয়োগ হয়েছে! প্রথম মাস ১০০% ফ্রি (৳${res.discountAmount} ছাড়)'
            : 'প্রোমো প্রয়োগ হয়েছে! ৳${res.discountAmount} ছাড়';
        _promoIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _appliedPromoCode = null;
        _promoDiscount = 0;
        _promoMessage = e.toString().replaceFirst('Exception: ', '');
        _promoIsError = true;
      });
    } finally {
      if (mounted) setState(() => _isCheckingPromo = false);
    }
  }

  Future<void> _copyBkashNumber() async {
    await Clipboard.setData(
      const ClipboardData(text: SubscriptionConfig.bkashPersonalNumber),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('বিকাশ নম্বর কপি করা হয়েছে: ${SubscriptionConfig.bkashPersonalNumber}'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _submitPayment({required int finalPrice}) async {
    if (finalPrice > 0 && !_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final isWelcomeAutoPromo =
          finalPrice == 0 && _appliedPromoCode == SubscriptionConfig.newUserPromoCode;

      if (isWelcomeAutoPromo) {
        await _billingService.activateNewUserWelcomePromo();
      } else {
        await _billingService.submitBkashPaymentRequest(
          planId: _selectedPlanId,
          senderPhone: finalPrice == 0 ? '' : _phoneController.text.trim(),
          trxId: finalPrice == 0 ? '' : _trxController.text.trim(),
          promoCode: _appliedPromoCode,
        );
      }
      _phoneController.clear();
      _trxController.clear();
      _promoController.clear();
      setState(() {
        _appliedPromoCode = null;
        _promoDiscount = 0;
        _promoMessage = null;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isWelcomeAutoPromo
                ? 'অভিনন্দন! CAFE100 কোডে আপনার ১ মাসের সব প্রিমিয়াম ফিচার অটোমেটিক চালু হয়েছে!'
                : (finalPrice == 0
                    ? 'ফ্রি প্রো অ্যাক্টিভেশন রিকোয়েস্ট পাঠানো হয়েছে! অ্যাডমিন অনুমোদন করলে প্রিমিয়াম চালু হবে।'
                    : 'পেমেন্ট রিকোয়েস্ট জমা হয়েছে! অ্যাডমিন যাচাই করে প্রিমিয়াম চালু করবেন।'),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = _billingService.currentSubscription;
    final isPro = _billingService.isProActive;
    final selectedPlan =
        SubscriptionConfig.getPlanById(_selectedPlanId) ?? SubscriptionConfig.yearly;

    return Scaffold(
      appBar: AppBar(
        title: const Text('প্রিমিয়াম সাবস্ক্রিপশন (Pro)'),
        backgroundColor: AppTheme.primaryBrown,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCurrentStatusCard(isPro, sub),
                const SizedBox(height: 20),
                _buildFeaturesCard(),
                const SizedBox(height: 20),
                _buildPlansSection(),
                const SizedBox(height: 16),
                _buildPromoCodeCard(selectedPlan),
                const SizedBox(height: 16),
                _buildPaymentOrFreeActivationSection(selectedPlan),
                const SizedBox(height: 24),
                _buildMyRequestsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStatusCard(bool isPro, dynamic sub) {
    String statusTitle = 'ফ্রি প্ল্যান চলছে';
    String statusSubtitle =
        'সর্বোচ্চ ${SubscriptionConfig.freeMenuItemLimit}টি মেনু আইটেম এবং ${SubscriptionConfig.freeTableLimit}টি টেবিল ব্যবহার করতে পারবেন।';
    Color badgeColor = Colors.grey.shade700;

    if (_billingService.isSuperAdmin) {
      statusTitle = 'সুপার অ্যাডমিন অ্যাকাউন্ট';
      statusSubtitle = 'সব ফিচার ও অ্যাডমিন অনুমোদন প্যানেল আনলক করা আছে।';
      badgeColor = Colors.deepPurple;
    } else if (isPro) {
      badgeColor = Colors.green.shade700;
      if (sub.isLifetime) {
        statusTitle = 'লাইফটাইম প্রো সক্রিয়';
        statusSubtitle = 'আপনার অ্যাকাউন্টে আজীবন প্রিমিয়াম সুবিধা চালু আছে।';
      } else {
        final expStr = sub.expiresAt != null
            ? DateFormat('dd MMM yyyy').format(sub.expiresAt!)
            : '';
        statusTitle = '${sub.planId == 'yearly' ? 'বাৎসরিক' : 'মাসিক'} প্রো সক্রিয়';
        statusSubtitle = 'মেয়াদ শেষ: $expStr (আর ${sub.daysRemaining} দিন বাকি)';
      }
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPro ? AppTheme.accentGold : Colors.grey.shade300,
          width: isPro ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: badgeColor.withValues(alpha: 0.12),
            child: Icon(
              isPro ? Icons.workspace_premium : Icons.storefront,
              color: isPro ? AppTheme.accentGold : badgeColor,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  statusSubtitle,
                  style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'প্রিমিয়াম প্ল্যানে যা যা থাকছে:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _featureRow(Icons.restaurant_menu, 'আনলিমিটেড মেনু আইটেম (ফ্রি-তে সর্বোচ্চ ${SubscriptionConfig.freeMenuItemLimit}টি)'),
          _featureRow(Icons.table_restaurant, 'আনলিমিটেড টেবিল ও QR কোড (ফ্রি-তে সর্বোচ্চ ${SubscriptionConfig.freeTableLimit}টি)'),
          _featureRow(Icons.card_giftcard, 'কাস্টমার লয়ালটি কার্ড ও প্রোমো কোড সিস্টেম'),
          _featureRow(Icons.bar_chart, 'পূর্ণাঙ্গ বিক্রয়-খরচ রিপোর্ট ও A4 PDF এক্সপোর্ট'),
          _featureRow(Icons.inventory_2, 'ইনভেন্টরি স্টক ও খরচ ম্যানেজমেন্ট'),
          _featureRow(Icons.palette, 'ওয়েব মেনুতে নিজের লোগো ও ব্র্যান্ড কালার'),
        ],
      ),
    );
  }

  Widget _featureRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryBrown),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13.5)),
          ),
          const Icon(Icons.check_circle, size: 16, color: Colors.green),
        ],
      ),
    );
  }

  Widget _buildPlansSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'প্ল্যান বাছাই করুন:',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 540;
            final cards = SubscriptionConfig.allPlans
                .map((plan) => _buildPlanCard(plan))
                .toList();

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[2]),
                ],
              );
            }
            return Column(
              children: cards
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: c,
                      ))
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildPlanCard(SubscriptionPlanInfo plan) {
    final isSelected = _selectedPlanId == plan.id;
    return InkWell(
      onTap: () {
        if (_selectedPlanId == plan.id) return;
        setState(() => _selectedPlanId = plan.id);
        if (_appliedPromoCode == SubscriptionConfig.newUserPromoCode &&
            plan.id != SubscriptionConfig.monthly.id) {
          _promoController.clear();
          setState(() {
            _appliedPromoCode = null;
            _promoDiscount = 0;
            _promoMessage =
                'CAFE100 শুধুমাত্র মাসিক প্রো (১ মাস) প্ল্যানের জন্য প্রযোজ্য।';
            _promoIsError = true;
          });
          return;
        }
        if (_appliedPromoCode != null || _promoController.text.trim().isNotEmpty) {
          _applyPromo();
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryBrown.withValues(alpha: 0.08)
              : AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppTheme.primaryBrown
                : (plan.isPopular ? AppTheme.accentGold : Colors.grey.shade300),
            width: isSelected ? 2.2 : 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (plan.isPopular)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'সেরা ভ্যালু',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryBrown,
                      ),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isSelected ? AppTheme.primaryBrown : Colors.grey,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              plan.titleBn,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              '৳${plan.priceBdt}',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryBrown,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.subtitle,
              style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromoCodeCard(SubscriptionPlanInfo plan) {
    final finalPrice =
        (plan.priceBdt - _promoDiscount).clamp(0, plan.priceBdt);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'প্রোমো কোড (ঐচ্ছিক)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          if (_billingService.canUseNewUserWelcomePromo &&
              _appliedPromoCode != SubscriptionConfig.newUserPromoCode) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.card_giftcard, color: Colors.green.shade700, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'নতুন অ্যাকাউন্ট উপহার! প্রথম মাস সব ফিচার ফ্রি পেতে ${SubscriptionConfig.newUserPromoCode} কোড ব্যবহার করুন।',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _isCheckingPromo
                        ? null
                        : () {
                            _promoController.text =
                                SubscriptionConfig.newUserPromoCode;
                            _applyPromo();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                    child: const Text(
                      SubscriptionConfig.newUserPromoCode,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _promoController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.local_offer_outlined),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isCheckingPromo ? null : _applyPromo,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBrown,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                child: _isCheckingPromo
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('প্রয়োগ'),
              ),
            ],
          ),
          if (_appliedPromoCode != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.green.withValues(alpha: 0.12),
                  label: Text(
                    '$_appliedPromoCode (-৳$_promoDiscount)',
                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  onDeleted: () {
                    _promoController.clear();
                    setState(() {
                      _appliedPromoCode = null;
                      _promoDiscount = 0;
                      _promoMessage = null;
                      _promoIsError = false;
                    });
                  },
                ),
                Text(
                  'পরিশোধযোগ্য: ৳$finalPrice',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppTheme.primaryBrown,
                  ),
                ),
              ],
            ),
          ] else if (_promoMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _promoMessage!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _promoIsError
                    ? Colors.red.shade700
                    : Colors.green.shade700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentOrFreeActivationSection(SubscriptionPlanInfo plan) {
    final finalPrice =
        (plan.priceBdt - _promoDiscount).clamp(0, plan.priceBdt);

    if (finalPrice == 0 && _appliedPromoCode != null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.shade400, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.green.shade700,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '100% ফ্রি প্রোমো',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'মোট পরিমাণ: ৳0 (আসল ৳${plan.priceBdt} • ছাড় ৳$_promoDiscount)',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Text(
                _appliedPromoCode == SubscriptionConfig.newUserPromoCode
                    ? 'নতুন অ্যাকাউন্টের জন্য ${SubscriptionConfig.newUserPromoCode} কোডে প্রথম মাস (৩০ দিন) ১০০% ফ্রি! নিচের বাটনে ক্লিক করলেই অটোমেটিক সব প্রো ফিচার সাথে সাথে চালু হয়ে যাবে।'
                    : '$_appliedPromoCode কোডে ১০০% ছাড় পাওয়া গেছে! এই প্ল্যানের জন্য কোনো বিকাশ পেমেন্ট বা TrxID লাগবে না। নিচের বাটনে ক্লিক করে ফ্রি অ্যাক্টিভেশন রিকোয়েস্ট পাঠান।',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Colors.green.shade900,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting
                    ? null
                    : () => _submitPayment(finalPrice: 0),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.workspace_premium),
                label: Text(
                  _isSubmitting
                      ? 'চালু হচ্ছে...'
                      : (_appliedPromoCode == SubscriptionConfig.newUserPromoCode
                          ? 'এখনই প্রথম মাস ফ্রি চালু করুন (৳0)'
                          : 'ফ্রি প্রো অ্যাক্টিভেশন রিকোয়েস্ট পাঠান (৳0)'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildBkashPaymentForm(plan, finalPrice);
  }

  Widget _buildBkashPaymentForm(SubscriptionPlanInfo plan, int finalPrice) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2136E).withValues(alpha: 0.4)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2136E),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'bKash Send Money',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _promoDiscount > 0
                        ? 'মোট পরিমাণ: ৳$finalPrice (আসল ৳${plan.priceBdt} • ছাড় ৳$_promoDiscount)'
                        : 'মোট পরিমাণ: ৳${plan.priceBdt} (${plan.titleBn})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.backgroundCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'বিকাশ পার্সোনাল নম্বর:',
                          style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                        ),
                        const SizedBox(height: 2),
                        SelectableText(
                          SubscriptionConfig.bkashPersonalNumber,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                            color: Color(0xFFE2136E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _copyBkashNumber,
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('কপি'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE2136E),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '১. উপরের নম্বরে ৳$finalPrice Send Money করুন।\n'
              '২. আপনার বিকাশ নম্বর ও TrxID নিচে লিখে সাবমিট করুন।\n'
              '৩. অ্যাডমিন যাচাই করে Approve করলে প্রিমিয়াম চালু হবে।',
              style: const TextStyle(fontSize: 12.5, height: 1.5, color: AppTheme.textDark),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'যে নম্বর থেকে টাকা পাঠিয়েছেন (Sender bKash)',
                hintText: '017XXXXXXXX',
                prefixIcon: Icon(Icons.phone_android),
                border: OutlineInputBorder(),
              ),
              validator: (val) {
                final v = val?.trim() ?? '';
                if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(v)) {
                  return 'সঠিক ১১ সংখ্যার বিকাশ নম্বর দিন';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _trxController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'bKash Transaction ID (TrxID)',
                hintText: 'যেমন: BKA7X92M1P',
                prefixIcon: Icon(Icons.receipt_long),
                border: OutlineInputBorder(),
              ),
              validator: (val) {
                final v = val?.trim().toUpperCase() ?? '';
                if (v.length < 6 || !RegExp(r'^[A-Z0-9]+$').hasMatch(v)) {
                  return 'সঠিক TrxID দিন (কমপক্ষে ৬ অক্ষর/সংখ্যা)';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting
                    ? null
                    : () => _submitPayment(finalPrice: finalPrice),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send),
                label: Text(
                  _isSubmitting
                      ? 'সাবমিট হচ্ছে...'
                      : 'পেমেন্ট তথ্য সাবমিট করুন (৳$finalPrice)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBrown,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyRequestsSection() {
    return StreamBuilder<List<PaymentRequestModel>>(
      stream: _billingService.watchMyPaymentRequests(),
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];
        if (requests.isEmpty) return const SizedBox.shrink();

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'আপনার পেমেন্ট রিকোয়েস্ট সমূহ:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...requests.map((req) {
                Color color = Colors.orange.shade700;
                String label = 'যাচাই চলছে (Pending)';
                if (req.status == 'approved') {
                  color = Colors.green.shade700;
                  label = 'অনুমোদিত (Approved)';
                } else if (req.status == 'rejected') {
                  color = Colors.red.shade700;
                  label = 'বাতিল (Rejected)';
                }
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(
                      req.amount == 0
                          ? '${req.planId.toUpperCase()} • ফ্রি (প্রোমো: ${req.promoCode ?? 'FREE'})'
                          : '${req.planId.toUpperCase()} • ৳${req.amount} • TrxID: ${req.trxId}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.amount == 0
                              ? 'ফ্রি প্রোমো আবেদন | ${DateFormat('dd MMM, hh:mm a').format(req.createdAt)}'
                              : 'নম্বর: ${req.senderPhone} | ${DateFormat('dd MMM, hh:mm a').format(req.createdAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (req.status == 'rejected' && req.rejectReason != null)
                          Text(
                            'কারণ: ${req.rejectReason}',
                            style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                          ),
                      ],
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
