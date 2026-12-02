import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../../core/config/subscription_config.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminPromoCodesScreen extends StatefulWidget {
  const AdminPromoCodesScreen({super.key, required this.adminService});

  final AdminService adminService;

  @override
  State<AdminPromoCodesScreen> createState() => _AdminPromoCodesScreenState();
}

class _AdminPromoCodesScreenState extends State<AdminPromoCodesScreen> {
  final Uuid _uuid = const Uuid();

  String _generateRandomCode() {
    const prefixes = ['PRO', 'CAFE', 'VIP', 'SAVE', 'GOLD'];
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    final prefix = prefixes[rnd.nextInt(prefixes.length)];
    final suffix = List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    return '$prefix$suffix';
  }

  Future<void> _showCreatePromoDialog({SubscriptionPromoModel? existing}) async {
    final codeController = TextEditingController(
      text: existing?.code ?? _generateRandomCode(),
    );
    final valueController = TextEditingController(
      text: existing != null ? existing.discountValue.toStringAsFixed(0) : '20',
    );
    final maxUsesController = TextEditingController(
      text: existing?.maxUses != null ? existing!.maxUses.toString() : '',
    );

    String discountType = existing?.discountType ?? 'percentage';
    String applicablePlan = existing?.applicablePlan ?? 'all';
    DateTime? expiresAt = existing?.expiresAt;
    bool isActive = existing?.isActive ?? true;
    String? formError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing == null ? AdminStrings.generatePromo : 'প্রোমো কোড এডিট',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryBrown,
            ),
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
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
                            labelText: 'প্রোমো কোড',
                            hintText: 'যেমন: PRO20',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'অটো জেনারেট',
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.primaryBrown,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          setDialogState(() {
                            codeController.text = _generateRandomCode();
                          });
                        },
                        icon: const Icon(Icons.auto_awesome_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'ডিসকাউন্টের ধরন',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'percentage',
                        label: Text('শতাংশ (%)'),
                        icon: Icon(Icons.percent_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: 'fixed',
                        label: Text('নির্দিষ্ট (৳)'),
                        icon: Icon(Icons.payments_outlined, size: 17),
                      ),
                    ],
                    selected: {discountType},
                    onSelectionChanged: (val) {
                      setDialogState(() => discountType = val.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valueController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: discountType == 'percentage'
                          ? 'ডিসকাউন্ট (%)'
                          : 'ডিসকাউন্ট (৳)',
                      hintText: discountType == 'percentage' ? '20' : '50',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: applicablePlan,
                    decoration: const InputDecoration(
                      labelText: 'কোন প্ল্যানের জন্য প্রযোজ্য',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('সব প্ল্যান')),
                      DropdownMenuItem(
                          value: 'monthly', child: Text('মাসিক প্রো (৳50)')),
                      DropdownMenuItem(
                          value: 'yearly', child: Text('বাৎসরিক প্রো (৳350)')),
                      DropdownMenuItem(
                          value: 'lifetime', child: Text('লাইফটাইম প্রো (৳2500)')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => applicablePlan = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: maxUsesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'সর্বোচ্চ ব্যবহার সংখ্যা (ঐচ্ছিক)',
                      hintText: 'খালি রাখলে আনলিমিটেড',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: expiresAt ??
                            DateTime.now().add(const Duration(days: 30)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 1095)),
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
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(
                      expiresAt == null
                          ? 'মেয়াদ নির্ধারণ করুন (ঐচ্ছিক)'
                          : 'মেয়াদ: ${AdminFormatters.formatDate(expiresAt)}',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('সক্রিয় (Active)'),
                    value: isActive,
                    activeThumbColor: AppTheme.primaryBrown,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      formError!,
                      style: const TextStyle(
                        color: AppTheme.errorRed,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(AdminStrings.cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                final code = codeController.text.trim().toUpperCase();
                final value = double.tryParse(valueController.text.trim()) ?? 0;
                final maxUses = maxUsesController.text.trim().isEmpty
                    ? null
                    : int.tryParse(maxUsesController.text.trim());

                if (code.length < 3) {
                  setDialogState(() => formError = 'কমপক্ষে ৩ অক্ষরের কোড দিন।');
                  return;
                }
                if (value <= 0 || (discountType == 'percentage' && value > 100)) {
                  setDialogState(() => formError = 'সঠিক ডিসকাউন্ট মান দিন।');
                  return;
                }

                final promo = SubscriptionPromoModel(
                  id: existing?.id ?? _uuid.v4(),
                  code: code,
                  discountType: discountType,
                  discountValue: value,
                  applicablePlan: applicablePlan,
                  maxUses: maxUses,
                  usedCount: existing?.usedCount ?? 0,
                  expiresAt: expiresAt,
                  isActive: isActive,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                );

                try {
                  await widget.adminService.saveSubscriptionPromo(promo);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(AdminStrings.promoCreatedSuccess),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    setDialogState(() {
                      formError = e.toString().replaceFirst('Exception: ', '');
                    });
                  }
                }
              },
              child: const Text('সংরক্ষণ করুন'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AdminStrings.promosTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'সাবস্ক্রিপশন পেমেন্টের জন্য ডিসকাউন্ট কোড জেনারেট করুন',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.lightBrown,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showCreatePromoDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(AdminStrings.generatePromo),
              ),
            ],
          ),
        ),
        _buildNewUserAutoPromoCard(),
        Expanded(
          child: StreamBuilder<List<SubscriptionPromoModel>>(
            stream: widget.adminService.watchSubscriptionPromos(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AdminLoadingView(message: AdminStrings.loading);
              }
              if (snapshot.hasError) {
                return AdminErrorView(
                  isPermissionDenied:
                      AdminService.isPermissionDenied(snapshot.error!),
                  errorMessage: snapshot.error.toString(),
                  onRetry: () => setState(() {}),
                );
              }

              final promos = snapshot.data ?? [];
              if (promos.isEmpty) {
                return const AdminEmptyView(
                  message: AdminStrings.noPromos,
                  icon: Icons.local_offer_outlined,
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: promos.length,
                itemBuilder: (context, index) => _buildPromoCard(promos[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNewUserAutoPromoCard() {
    return StreamBuilder<NewUserPromoConfigModel>(
      stream: widget.adminService.watchNewUserPromoConfig(),
      builder: (context, snapshot) {
        final config = snapshot.data ?? const NewUserPromoConfigModel();
        final isEnabled = config.enabled;

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isEnabled ? Colors.green.shade50 : AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEnabled
                  ? Colors.green.shade400
                  : AppTheme.lightBrown.withValues(alpha: 0.25),
              width: isEnabled ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: (isEnabled ? Colors.green.shade700 : Colors.grey)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: isEnabled ? Colors.green.shade800 : Colors.grey,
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
                            const Flexible(
                              child: Text(
                                'নতুন অ্যাকাউন্ট অটো ফ্রি প্রো',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppTheme.textDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryBrown,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                SubscriptionConfig.newUserPromoCode,
                                style: TextStyle(
                                  color: AppTheme.accentGold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11.5,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isEnabled
                              ? 'চালু আছে — নতুন অ্যাকাউন্ট খুললেই ১ম মাস ${SubscriptionConfig.newUserPromoCode} কোডে সব ফিচার ফ্রি চালু হবে'
                              : 'বন্ধ আছে — নতুন অ্যাকাউন্টে ${SubscriptionConfig.newUserPromoCode} অফারটি এখন ব্যবহার করা যাবে না',
                          style: TextStyle(
                            fontSize: 12,
                            color: isEnabled
                                ? Colors.green.shade900
                                : AppTheme.lightBrown,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isEnabled,
                    activeThumbColor: Colors.green.shade700,
                    onChanged: (val) async {
                      try {
                        await widget.adminService.setNewUserPromoEnabled(val);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                val
                                    ? '${SubscriptionConfig.newUserPromoCode} নতুন অ্যাকাউন্ট অফার চালু করা হয়েছে!'
                                    : '${SubscriptionConfig.newUserPromoCode} নতুন অ্যাকাউন্ট অফার বন্ধ করা হয়েছে!',
                              ),
                              backgroundColor: val ? Colors.green : Colors.orange,
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('ত্রুটি: $e'),
                              backgroundColor: AppTheme.errorRed,
                            ),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'মেয়াদ: ${config.durationDays} দিন (১ম মাস)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'শুধু নতুন অ্যাকাউন্ট (১ বার)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'ব্যবহার হয়েছে: ${config.totalRedemptions} জন',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPromoCard(SubscriptionPromoModel promo) {
    final discountText = promo.discountType == 'percentage'
        ? '${promo.discountValue.toStringAsFixed(0)}% ছাড়'
        : '৳${promo.discountValue.toStringAsFixed(0)} ছাড়';

    final statusColor = promo.isUsable ? Colors.green.shade700 : Colors.grey;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.surfaceWhite,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: promo.isUsable
              ? AppTheme.accentGold.withValues(alpha: 0.6)
              : AppTheme.lightBrown.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBrown.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.primaryBrown.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    promo.code,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 1.2,
                      color: AppTheme.primaryBrown,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'কোড কপি করুন',
                  icon: const Icon(Icons.copy_rounded,
                      size: 18, color: AppTheme.lightBrown),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: promo.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(AdminStrings.promoCopied),
                      ),
                    );
                  },
                ),
                const Spacer(),
                Switch(
                  value: promo.isActive,
                  activeThumbColor: Colors.green.shade700,
                  onChanged: (v) =>
                      widget.adminService.toggleSubscriptionPromo(promo.id, v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: statusColor.withValues(alpha: 0.12),
                  label: Text(
                    discountText,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'প্ল্যান: ${AdminFormatters.planDisplayName(promo.applicablePlan)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    promo.maxUses != null
                        ? 'ব্যবহার: ${promo.usedCount}/${promo.maxUses}'
                        : 'ব্যবহার: ${promo.usedCount} বার',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (promo.expiresAt != null)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      'মেয়াদ: ${AdminFormatters.formatDate(promo.expiresAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: promo.isExpired ? AppTheme.errorRed : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _showCreatePromoDialog(existing: promo),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('এডিট'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
                  onPressed: () async {
                    await widget.adminService.deleteSubscriptionPromo(promo.id);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(AdminStrings.promoDeletedSuccess),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text('মুছুন'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
