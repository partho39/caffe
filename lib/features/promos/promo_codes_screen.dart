import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../models/promo_code_model.dart';
import '../../services/billing/billing_service.dart';
import '../../services/promo/promo_code_service.dart';
import '../../shared/widgets/pro_feature_gate.dart';

class PromoCodesScreen extends StatefulWidget {
  const PromoCodesScreen({super.key});

  @override
  State<PromoCodesScreen> createState() => _PromoCodesScreenState();
}

class _PromoCodesScreenState extends State<PromoCodesScreen> {
  final PromoCodeService _promoService = PromoCodeService();
  final Uuid _uuid = const Uuid();

  String _generateRandomCode({int length = 7}) {
    const prefixes = ['CAFE', 'BREW', 'LATTE', 'CUP', 'BEAN'];
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    final prefix = prefixes[rnd.nextInt(prefixes.length)];
    final suffix = List.generate(
      length - prefix.length > 2 ? length - prefix.length : 3,
      (_) => chars[rnd.nextInt(chars.length)],
    ).join();
    return '$prefix$suffix';
  }

  void _showCreatePromoDialog({PromoCodeModel? existing}) {
    final codeController = TextEditingController(
      text: existing?.code ?? _generateRandomCode(),
    );
    final valueController = TextEditingController(
      text: existing != null ? existing.discountValue.toStringAsFixed(0) : '10',
    );
    final minOrderController = TextEditingController(
      text: existing != null && existing.minOrderAmount > 0
          ? existing.minOrderAmount.toStringAsFixed(0)
          : '',
    );
    final maxUsesController = TextEditingController(
      text: existing?.maxUses != null ? existing!.maxUses.toString() : '',
    );

    String discountType = existing?.discountType ?? 'percentage';
    DateTime? expiresAt = existing?.expiresAt;
    bool isActive = existing?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Generate Promo Code' : 'Edit Promo Code',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryBrown,
            ),
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Promo Code',
                            hintText: 'e.g. COFFEE20',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Auto-Generate Code',
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.primaryBrown,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          setDialogState(() {
                            codeController.text = _generateRandomCode();
                          });
                        },
                        icon: const Icon(Icons.auto_awesome),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Discount Type',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'percentage',
                        label: Text('Percentage (%)'),
                        icon: Icon(Icons.percent),
                      ),
                      ButtonSegment(
                        value: 'fixed',
                        label: Text('Fixed (Tk)'),
                        icon: Icon(Icons.money),
                      ),
                    ],
                    selected: {discountType},
                    onSelectionChanged: (val) {
                      setDialogState(() {
                        discountType = val.first;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: valueController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: discountType == 'percentage'
                          ? 'Discount Percentage (%)'
                          : 'Discount Amount (Tk)',
                      border: const OutlineInputBorder(),
                      suffixText: discountType == 'percentage' ? '%' : 'Tk',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minOrderController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Order (Tk)',
                            hintText: '0 (Optional)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: maxUsesController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max Uses',
                            hintText: 'Unlimited',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event, color: AppTheme.primaryBrown),
                    title: Text(
                      expiresAt == null
                          ? 'No Expiry Date'
                          : 'Expires: ${expiresAt!.toLocal().toString().split(' ')[0]}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (expiresAt != null)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              setDialogState(() => expiresAt = null);
                            },
                          ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: expiresAt ??
                                  DateTime.now().add(const Duration(days: 30)),
                              firstDate: DateTime.now(),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365 * 2)),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                expiresAt = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  23,
                                  59,
                                  59,
                                );
                              });
                            }
                          },
                          child: const Text('Pick Date'),
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: isActive,
                    onChanged: (val) => setDialogState(() => isActive = val),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBrown,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final code = codeController.text.trim().toUpperCase();
                final val = double.tryParse(valueController.text.trim()) ?? 0;
                if (code.isEmpty || val <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a valid code and discount value.'),
                    ),
                  );
                  return;
                }
                if (discountType == 'percentage' && val > 100) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Percentage discount cannot exceed 100%.'),
                    ),
                  );
                  return;
                }

                final minOrder =
                    double.tryParse(minOrderController.text.trim()) ?? 0.0;
                final maxUses = int.tryParse(maxUsesController.text.trim());

                final promo = PromoCodeModel(
                  id: existing?.id ?? _uuid.v4(),
                  shopId: existing?.shopId ?? 'default_shop',
                  code: code,
                  discountType: discountType,
                  discountValue: val,
                  minOrderAmount: minOrder,
                  maxUses: maxUses,
                  usedCount: existing?.usedCount ?? 0,
                  expiresAt: expiresAt,
                  isActive: isActive,
                );

                await _promoService.savePromoCode(promo);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        existing == null
                            ? 'Promo code $code created!'
                            : 'Promo code $code updated!',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: Text(existing == null ? 'Create Code' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!BillingService().isProActive) {
      return const ProLockedView(
        featureName: 'প্রোমো কোড ও ডিসকাউন্ট',
        description:
            'কাস্টমারদের জন্য ডিসকাউন্ট প্রোমো কোড তৈরি ও পরিচালনা করতে প্রো প্ল্যানে আপগ্রেড করুন।',
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Promo Codes & Discounts',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Generate discount codes for customers ordering via table QR web app',
                    style: TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => _showCreatePromoDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Generate Promo Code'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBrown,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: StreamBuilder<List<PromoCodeModel>>(
              stream: _promoService.getPromoCodes(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final promos = snapshot.data ?? [];
                if (promos.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_offer_outlined,
                          size: 64,
                          color: AppTheme.lightBrown.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No promo codes yet.',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Create a promo code to offer discounts on table QR orders.',
                          style: TextStyle(color: AppTheme.lightBrown),
                        ),
                      ],
                    ),
                  );
                }

                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 380,
                    mainAxisExtent: 210,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: promos.length,
                  itemBuilder: (context, index) {
                    final p = promos[index];
                    final isExpired = p.isExpired;
                    final isExhausted = p.isUsageExhausted;
                    final effectivelyActive = p.isActive && !isExpired && !isExhausted;

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: effectivelyActive
                              ? AppTheme.accentGold
                              : Colors.grey.shade300,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryBrown,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  p.code,
                                  style: const TextStyle(
                                    color: AppTheme.accentGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy Code',
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: p.code));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Copied ${p.code}!')),
                                  );
                                },
                              ),
                              const Spacer(),
                              Switch(
                                value: p.isActive,
                                activeColor: AppTheme.primaryBrown,
                                onChanged: (val) =>
                                    _promoService.togglePromoStatus(p.id, val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            p.discountType == 'percentage'
                                ? '${p.discountValue.toStringAsFixed(0)}% OFF'
                                : 'Tk ${p.discountValue.toStringAsFixed(0)} OFF',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (p.minOrderAmount > 0)
                                'Min: Tk ${p.minOrderAmount.toStringAsFixed(0)}',
                              p.maxUses != null
                                  ? 'Uses: ${p.usedCount}/${p.maxUses}'
                                  : 'Used: ${p.usedCount} times',
                              if (p.expiresAt != null)
                                'Exp: ${p.expiresAt!.toLocal().toString().split(' ')[0]}',
                            ].join(' • '),
                            style: const TextStyle(
                              color: AppTheme.lightBrown,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: effectivelyActive
                                      ? Colors.green.withOpacity(0.12)
                                      : Colors.red.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isExpired
                                      ? 'EXPIRED'
                                      : isExhausted
                                          ? 'LIMIT REACHED'
                                          : p.isActive
                                              ? 'ACTIVE'
                                              : 'PAUSED',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: effectivelyActive
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    icon: const Icon(Icons.edit_outlined, size: 20),
                                    onPressed: () =>
                                        _showCreatePromoDialog(existing: p),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(Icons.delete_outline,
                                        color: AppTheme.errorRed, size: 20),
                                    onPressed: () =>
                                        _promoService.deletePromoCode(p.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
