import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../core/theme/app_theme.dart';
import '../../services/billing/billing_service.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final BillingService _billingService = BillingService();
  List<ProductDetails> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final products = await _billingService.getProProductDetails();
    setState(() {
      _products = products;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Caffee - Pro Plans'),
        backgroundColor: AppTheme.primaryBrown,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 650),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
              border: Border.all(color: AppTheme.accentGold, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: Icon(Icons.workspace_premium, size: 64, color: AppTheme.accentGold),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    'Upgrade to Pro',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    'Unlock unlimited tables, KDS, loyalty cards, PDF reports, and POS printing.',
                    style: TextStyle(fontSize: 14, color: AppTheme.lightBrown),
                    textAlign: TextAlign.center,
                  ),
                ),
                const Divider(height: 32),
                const Text('What\'s Included in Pro:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                _buildFeatureRow(Icons.table_restaurant, 'Unlimited Tables & QR Code Generation'),
                _buildFeatureRow(Icons.kitchen, 'Kitchen Display System (KDS)'),
                _buildFeatureRow(Icons.loyalty, 'Customer Loyalty Card & Points Discount System'),
                _buildFeatureRow(Icons.print, 'Ultra HD Business Card & Financial Report PDF Export'),
                _buildFeatureRow(Icons.inventory, 'Inventory Stock Alerts & Expense Tracking'),
                _buildFeatureRow(Icons.print_outlined, 'Bluetooth & USB POS Thermal Receipt Printing'),
                _buildFeatureRow(Icons.support_agent, 'Priority 24/7 Support & Custom Branding'),
                const SizedBox(height: 32),
                const Text('Select Your Plan:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          bool isWide = constraints.maxWidth > 500;
                          
                          // Fallback mock cards if Play Store products aren't fetched yet
                          final yearlyCard = _buildPlanCard(
                            title: '1 Year Pro Plan',
                            price: '\$0.99',
                            subtitle: 'Billed annually',
                            onPressed: () {
                              final p = _products.firstWhere(
                                (prod) => prod.id == BillingService.yearlySubscriptionId,
                                orElse: () => _products.isNotEmpty ? _products.first : throw Exception('Product not available'),
                              );
                              _billingService.buyProPlan(p);
                            },
                          );

                          final lifetimeCard = _buildPlanCard(
                            title: 'Lifetime Pro Plan',
                            price: '\$4.99',
                            subtitle: 'One-time payment',
                            isPopular: true,
                            onPressed: () {
                              final p = _products.firstWhere(
                                (prod) => prod.id == BillingService.lifetimePurchaseId,
                                orElse: () => _products.length > 1 ? _products[1] : (_products.isNotEmpty ? _products.first : throw Exception('Product not available')),
                              );
                              _billingService.buyProPlan(p);
                            },
                          );

                          if (isWide) {
                            return Row(
                              children: [
                                Expanded(child: yearlyCard),
                                const SizedBox(width: 16),
                                Expanded(child: lifetimeCard),
                              ],
                            );
                          } else {
                            return Column(
                              children: [
                                yearlyCard,
                                const SizedBox(height: 16),
                                lifetimeCard,
                              ],
                            );
                          }
                        },
                      ),
                const SizedBox(height: 24),
                Center(
                  child: TextButton(
                    onPressed: () async {
                      await _billingService.restorePurchases();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Restoring purchases...')),
                        );
                      }
                    },
                    child: const Text('Restore Previous Purchases'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanCard({
    required String title,
    required String price,
    required String subtitle,
    required VoidCallback onPressed,
    bool isPopular = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isPopular ? AppTheme.primaryBrown.withOpacity(0.05) : AppTheme.backgroundCream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPopular ? AppTheme.accentGold : Colors.grey.withOpacity(0.3),
          width: isPopular ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isPopular)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppTheme.accentGold,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text('BEST VALUE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primaryBrown)),
            ),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24, color: AppTheme.primaryBrown)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: isPopular ? AppTheme.primaryBrown : AppTheme.accentGold,
                foregroundColor: isPopular ? Colors.white : AppTheme.primaryBrown,
              ),
              child: const Text('Select Plan'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.accentGold),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: AppTheme.textDark))),
        ],
      ),
    );
  }
}
