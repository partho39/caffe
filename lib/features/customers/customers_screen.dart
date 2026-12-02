import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/theme/app_theme.dart';
import '../../models/customer_model.dart';
import '../../services/billing/billing_service.dart';
import '../../services/customer/customer_service.dart';
import '../../services/customer/loyalty_card_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../shared/widgets/pro_feature_gate.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final CustomerService _customerService = CustomerService();
  final TextEditingController _searchController = TextEditingController();

  int _selectedTab = 0; // 0 = Royal Customers, 1 = Regular Customers
  String _searchQuery = '';
  RoyalRuleSettings _royalSettings = const RoyalRuleSettings();

  @override
  void initState() {
    super.initState();
    _loadRoyalSettings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRoyalSettings() async {
    final settings = await ShopSettingsService.getRoyalSettings();
    if (mounted) {
      setState(() => _royalSettings = settings);
    }
  }

  void _showGenerateCardDialog() {
    final nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Generate Royal Card'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'নতুন রয়েল কাস্টমারের জন্য ডিজিটাল লয়্যালটি কার্ড তৈরি করুন।',
              style: TextStyle(fontSize: 13, color: AppTheme.lightBrown),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Customer Name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              final shopId = FirebaseAuth.instance.currentUser?.uid ?? 'default_shop';
              await CustomerService.updateCustomerLoyalty(
                shopId,
                name,
                0.0,
                forceRoyal: true,
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                setState(() => _selectedTab = 0);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name-এর জন্য Royal Card তৈরি হয়েছে!')),
                );
              }
            },
            icon: const Icon(Icons.workspace_premium, size: 18),
            label: const Text('Generate Card'),
          ),
        ],
      ),
    );
  }

  void _showAutoRoyalSettingsDialog() {
    bool enabled = _royalSettings.autoRoyalEnabled;
    final ordersController = TextEditingController(
      text: _royalSettings.minOrdersForRoyal.toString(),
    );
    final spentController = TextEditingController(
      text: _royalSettings.minSpentForRoyal.toStringAsFixed(0),
    );

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppTheme.primaryBrown),
              SizedBox(width: 8),
              Text('Auto-Royal Rule'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'অটোমেটিক রয়েল আপগ্রেড',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'নির্দিষ্ট অর্ডার বা খরচ পূরণ হলে সাধারণ কাস্টমার অটো রয়েল হবে।',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: enabled,
                  activeColor: AppTheme.primaryBrown,
                  onChanged: (val) => setDialogState(() => enabled = val),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ordersController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Minimum Orders (যেমন: 5)',
                    prefixIcon: Icon(Icons.receipt_long_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: spentController,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Minimum Spent ৳ (যেমন: 1000)',
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final minOrders = int.tryParse(ordersController.text.trim()) ?? 5;
                final minSpent = double.tryParse(spentController.text.trim()) ?? 1000.0;
                final updated = RoyalRuleSettings(
                  autoRoyalEnabled: enabled,
                  minOrdersForRoyal: minOrders < 1 ? 1 : minOrders,
                  minSpentForRoyal: minSpent < 1 ? 100 : minSpent,
                );
                await ShopSettingsService.saveRoyalSettings(updated);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) {
                  setState(() => _royalSettings = updated);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Auto-Royal নিয়ম সেভ করা হয়েছে!')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(CustomerModel customer) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Customer'),
        content: Text(
          'আপনি কি নিশ্চিত যে ${customer.name}-কে ডিলিট করতে চান?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _customerService.deleteCustomer(customer.id);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Customer deleted successfully!')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleRoyalStatus(CustomerModel customer, bool makeRoyal) async {
    await _customerService.setCustomerRoyalStatus(customer.id, makeRoyal);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            makeRoyal
                ? '${customer.name} এখন Royal Customer!'
                : '${customer.name}-কে Regular Customers-এ সরানো হয়েছে।',
          ),
        ),
      );
    }
  }

  Future<void> _downloadCard(CustomerModel customer) async {
    String shopName = await ShopSettingsService.getShopName();
    String baseUrl = await ShopSettingsService.resolveActiveQrBaseUrl();
    await LoyaltyCardService.downloadBusinessCard(
      customer,
      shopName,
      baseUrl: baseUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!BillingService().isProActive) {
      return const ProLockedView(
        featureName: 'লয়ালটি ও কাস্টমার কার্ড',
        description:
            'কাস্টমার লয়ালটি পয়েন্ট ও ডিজিটাল মেম্বারশিপ কার্ড ব্যবহার করতে প্রো প্ল্যানে আপগ্রেড করুন।',
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Header Row
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customers & Loyalty',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  Text(
                    'রয়েল মেম্বার ও সাধারণ কাস্টমার ম্যানেজমেন্ট',
                    style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _showAutoRoyalSettingsDialog,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryBrown,
                      side: BorderSide(color: AppTheme.primaryBrown.withOpacity(0.35)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.tune, size: 17),
                    label: const Text('Rule', style: TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _showGenerateCardDialog,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium, size: 18),
                    label: const Text('Generate Card', style: TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Search Bar
          TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'নাম বা কার্ড কোড দিয়ে খুঁজুন...',
              hintStyle: const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
              prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.lightBrown),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Stream of all customers -> split into Royal & Regular
          Expanded(
            child: StreamBuilder<List<CustomerModel>>(
              stream: _customerService.getCustomers(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allCustomers = snapshot.data ?? [];
                final filtered = _searchQuery.isEmpty
                    ? allCustomers
                    : allCustomers.where((c) {
                        return c.name.toLowerCase().contains(_searchQuery) ||
                            c.cardCode.toLowerCase().contains(_searchQuery);
                      }).toList();

                final royalCustomers = filtered.where((c) => c.isRoyal).toList();
                final regularCustomers = filtered.where((c) => !c.isRoyal).toList();

                final totalRoyal = allCustomers.where((c) => c.isRoyal).length;
                final totalRegular = allCustomers.where((c) => !c.isRoyal).length;

                return Column(
                  children: [
                    // Segmented Tab Switcher
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBrown.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _SegmentTabButton(
                              selected: _selectedTab == 0,
                              icon: Icons.workspace_premium,
                              label: 'Royal ($totalRoyal)',
                              onTap: () => setState(() => _selectedTab = 0),
                            ),
                          ),
                          Expanded(
                            child: _SegmentTabButton(
                              selected: _selectedTab == 1,
                              icon: Icons.people_outline,
                              label: 'Regular ($totalRegular)',
                              onTap: () => setState(() => _selectedTab = 1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // List Content
                    Expanded(
                      child: _selectedTab == 0
                          ? _buildRoyalList(royalCustomers)
                          : _buildRegularList(regularCustomers),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoyalList(List<CustomerModel> customers) {
    if (customers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.workspace_premium_outlined,
                size: 52,
                color: AppTheme.accentGold.withOpacity(0.8),
              ),
              const SizedBox(height: 10),
              const Text(
                'এখনো কোনো Royal Customer নেই',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '"Generate Card" দিয়ে নতুন কার্ড তৈরি করুন অথবা Regular ট্যাব থেকে কাস্টমারকে Make Royal করুন।',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.lightBrown),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: customers.length,
      itemBuilder: (context, index) => _RoyalCustomerCard(
        customer: customers[index],
        onDownload: () => _downloadCard(customers[index]),
        onDemoteToRegular: () => _toggleRoyalStatus(customers[index], false),
        onDelete: () => _showDeleteConfirmation(customers[index]),
      ),
    );
  }

  Widget _buildRegularList(List<CustomerModel> customers) {
    if (customers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.people_outline,
                size: 50,
                color: AppTheme.lightBrown.withOpacity(0.6),
              ),
              const SizedBox(height: 10),
              const Text(
                'কোনো সাধারণ কাস্টমার পাওয়া যায়নি',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'অর্ডার সম্পন্ন হলে সাধারণ কাস্টমারদের তালিকা এখানে দেখা যাবে।',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.lightBrown),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: customers.length,
      itemBuilder: (context, index) => _RegularCustomerCard(
        customer: customers[index],
        royalSettings: _royalSettings,
        onMakeRoyal: () => _toggleRoyalStatus(customers[index], true),
        onDelete: () => _showDeleteConfirmation(customers[index]),
      ),
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SegmentTabButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryBrown : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.primaryBrown.withOpacity(0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? AppTheme.accentGold : AppTheme.primaryBrown,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.primaryBrown,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoyalCustomerCard extends StatelessWidget {
  final CustomerModel customer;
  final VoidCallback onDownload;
  final VoidCallback onDemoteToRegular;
  final VoidCallback onDelete;

  const _RoyalCustomerCard({
    required this.customer,
    required this.onDownload,
    required this.onDemoteToRegular,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final int points = customer.loyaltyPoints;
    final int nextTarget = points >= 100 ? 200 : 100;
    final double progress = (points / nextTarget).clamp(0.0, 1.0);

    String tierLabel;
    String progressText;
    Color tierColor;

    if (points >= 200) {
      tierLabel = '20% OFF VIP';
      progressText = '🔥 20% Discount Unlocked!';
      tierColor = const Color(0xFFB45309);
    } else if (points >= 100) {
      tierLabel = '10% OFF GOLD';
      progressText = '${200 - points} pts to 20% Off';
      tierColor = const Color(0xFFD97706);
    } else {
      tierLabel = 'ROYAL';
      progressText = '${100 - points} pts to 10% Off';
      tierColor = AppTheme.primaryBrown;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            AppTheme.accentGold.withOpacity(0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.accentGold.withOpacity(0.55),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrown.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: AppTheme.primaryBrown,
                  child: const Icon(
                    Icons.workspace_premium,
                    color: AppTheme.accentGold,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              customer.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: tierColor.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: tierColor.withOpacity(0.4)),
                            ),
                            child: Text(
                              tierLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: tierColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        customer.cardCode,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.lightBrown,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: AppTheme.primaryBrown),
                  onSelected: (value) {
                    if (value == 'regular') {
                      onDemoteToRegular();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'regular',
                      child: Row(
                        children: [
                          Icon(Icons.person_outline, size: 18),
                          SizedBox(width: 8),
                          Text('Move to Regular'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: AppTheme.errorRed),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: AppTheme.errorRed)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3 Stat Pills
            Row(
              children: [
                _StatPill(
                  icon: Icons.receipt_long_outlined,
                  label: 'Orders',
                  value: '${customer.totalOrders}',
                ),
                const SizedBox(width: 8),
                _StatPill(
                  icon: Icons.payments_outlined,
                  label: 'Spent',
                  value: '৳${customer.totalSpent.toStringAsFixed(0)}',
                ),
                const SizedBox(width: 8),
                _StatPill(
                  icon: Icons.star_rounded,
                  label: 'Points',
                  value: '$points Pts',
                  highlight: true,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Progress Bar + Download button
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        progressText,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.lightBrown,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: AppTheme.primaryBrown.withOpacity(0.1),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentGold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: onDownload,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBrown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Card PNG', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: highlight
              ? Colors.amber.withOpacity(0.16)
              : AppTheme.primaryBrown.withOpacity(0.05),
          borderRadius: BorderRadius.circular(9),
          border: highlight
              ? Border.all(color: Colors.amber.withOpacity(0.5))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: highlight ? const Color(0xFFB45309) : AppTheme.lightBrown,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: highlight ? const Color(0xFFB45309) : AppTheme.lightBrown,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: highlight ? const Color(0xFF92400E) : AppTheme.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegularCustomerCard extends StatelessWidget {
  final CustomerModel customer;
  final RoyalRuleSettings royalSettings;
  final VoidCallback onMakeRoyal;
  final VoidCallback onDelete;

  const _RegularCustomerCard({
    required this.customer,
    required this.royalSettings,
    required this.onMakeRoyal,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppTheme.lightBrown.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppTheme.primaryBrown.withOpacity(0.1),
              child: const Icon(Icons.person_outline, color: AppTheme.primaryBrown),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Orders: ${customer.totalOrders}  •  Spent: ৳${customer.totalSpent.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.lightBrown,
                    ),
                  ),
                  if (royalSettings.autoRoyalEnabled) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Auto-Royal: ${customer.totalOrders}/${royalSettings.minOrdersForRoyal} orders বা ৳${customer.totalSpent.toStringAsFixed(0)}/৳${royalSettings.minSpentForRoyal.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.primaryBrown.withOpacity(0.75),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: onMakeRoyal,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentGold,
                foregroundColor: AppTheme.textDark,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: const Size(0, 34),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.workspace_premium, size: 15),
              label: const Text(
                'Make Royal',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, color: AppTheme.errorRed, size: 20),
              tooltip: 'Delete',
            ),
          ],
        ),
      ),
    );
  }
}
