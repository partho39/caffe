import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../core/config/subscription_config.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key, required this.adminService});

  final AdminService adminService;

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final Uuid _uuid = const Uuid();

  Future<void> _showComposeOrRepushDialog({
    AdminNotificationModel? existing,
  }) async {
    final isRepush = existing != null;
    final titleController = TextEditingController(
      text: existing?.title ?? '',
    );
    final messageController = TextEditingController(
      text: existing?.message ?? '',
    );
    final promoCodeController = TextEditingController(
      text: existing?.promoCode ?? '',
    );

    String type = existing?.type ?? 'promo';
    String targetAudience = existing?.targetAudience ?? 'all';
    bool isActive = true;
    bool isSending = false;
    String? formError;

    List<SubscriptionPromoModel> activePromos = [];
    try {
      final list = await widget.adminService.watchSubscriptionPromos().first;
      activePromos = list.where((p) => p.isUsable).toList();
    } catch (_) {}

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(Icons.campaign_rounded, color: AppTheme.primaryBrown),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isRepush
                      ? 'নোটিফিকেশন চ্যানেলে আবার পাঠান'
                      : 'নতুন পুশ নোটিফিকেশন',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryBrown,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'ধরন নির্বাচন করুন',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'promo',
                        label: Text('প্রোমো'),
                        icon: Icon(Icons.local_offer_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: 'announcement',
                        label: Text('ঘোষণা'),
                        icon: Icon(Icons.campaign_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: 'update',
                        label: Text('আপডেট'),
                        icon: Icon(Icons.system_update_outlined, size: 16),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: isRepush
                        ? null
                        : (val) => setDialogState(() => type = val.first),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: targetAudience,
                    decoration: const InputDecoration(
                      labelText: 'কাদের কাছে যাবে',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text('সব ব্যবহারকারী (All Users)'),
                      ),
                      DropdownMenuItem(
                        value: 'free',
                        child: Text('শুধুমাত্র ফ্রি ব্যবহারকারী (Free Plan)'),
                      ),
                      DropdownMenuItem(
                        value: 'pro',
                        child: Text('শুধুমাত্র প্রো ব্যবহারকারী (Pro Plan)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => targetAudience = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleController,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'শিরোনাম (Title)',
                      hintText: 'যেমন: বিশেষ প্রোমো অফার!',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageController,
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'বার্তা (Message)',
                      hintText: 'ব্যবহারকারীদের জন্য বিস্তারিত অফার বা বার্তা লিখুন...',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: promoCodeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'প্রোমো কোড (ঐচ্ছিক)',
                      hintText: 'যেমন: CAFE100 বা PRO20',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: Colors.green.withValues(alpha: 0.12),
                        label: const Text(
                          '${SubscriptionConfig.newUserPromoCode} (নতুন ইউজার)',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () {
                          setDialogState(() {
                            promoCodeController.text =
                                SubscriptionConfig.newUserPromoCode;
                            if (titleController.text.trim().isEmpty) {
                              titleController.text =
                                  'নতুন অ্যাকাউন্টে ১ মাস ফ্রি!';
                            }
                            if (messageController.text.trim().isEmpty) {
                              messageController.text =
                                  'নতুন অ্যাকাউন্ট খোলার পর প্রথম মাস সব প্রো ফিচার ফ্রি ব্যবহার করতে CAFE100 কোডটি ব্যবহার করুন।';
                            }
                          });
                        },
                      ),
                      ...activePromos.map((p) {
                        final disc = p.discountType == 'percentage'
                            ? '${p.discountValue.toStringAsFixed(0)}%'
                            : '৳${p.discountValue.toStringAsFixed(0)}';
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${p.code} ($disc)',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            setDialogState(() {
                              promoCodeController.text = p.code;
                              if (titleController.text.trim().isEmpty) {
                                titleController.text =
                                    'প্রোমো কোড ${p.code} ($disc ছাড়)!';
                              }
                              if (messageController.text.trim().isEmpty) {
                                messageController.text =
                                    'সাবস্ক্রিপশনে $disc ছাড় পেতে ${p.code} প্রোমো কোডটি ব্যবহার করুন।';
                              }
                            });
                          },
                        );
                      }),
                    ],
                  ),
                  if (!isRepush) ...[
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('চ্যানেলে সক্রিয় রাখুন'),
                      value: isActive,
                      activeThumbColor: AppTheme.primaryBrown,
                      onChanged: (v) => setDialogState(() => isActive = v),
                    ),
                  ],
                  if (formError != null) ...[
                    const SizedBox(height: 6),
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
              onPressed: isSending ? null : () => Navigator.pop(ctx),
              child: const Text(AdminStrings.cancel),
            ),
            ElevatedButton.icon(
              onPressed: isSending
                  ? null
                  : () async {
                      final title = titleController.text.trim();
                      final message = messageController.text.trim();
                      final promo = promoCodeController.text.trim().toUpperCase();
                      if (title.isEmpty || message.isEmpty) {
                        setDialogState(() {
                          formError = 'শিরোনাম এবং বার্তা উভয়ই লিখুন।';
                        });
                        return;
                      }

                      setDialogState(() {
                        isSending = true;
                        formError = null;
                      });

                      try {
                        if (isRepush) {
                          await widget.adminService.repushAdminNotification(
                            existing,
                            updatedTitle: title,
                            updatedMessage: message,
                            updatedPromoCode: promo,
                            updatedTargetAudience: targetAudience,
                          );
                        } else {
                          await widget.adminService.pushAdminNotification(
                            id: _uuid.v4(),
                            title: title,
                            message: message,
                            type: type,
                            promoCode: promo.isEmpty ? null : promo,
                            targetAudience: targetAudience,
                            isActive: isActive,
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isRepush
                                    ? AdminStrings.repushSuccess
                                    : AdminStrings.pushSentSuccess,
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            isSending = false;
                            formError =
                                e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      }
                    },
              icon: isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                isRepush ? 'আবার পুশ করুন' : 'পুশ পাঠান',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _audienceLabel(String audience) {
    switch (audience) {
      case 'free':
        return 'ফ্রি ইউজার';
      case 'pro':
        return 'প্রো ইউজার';
      default:
        return 'সব ইউজার';
    }
  }

  ({String label, Color color, IconData icon}) _typeMeta(String type) {
    switch (type) {
      case 'announcement':
        return (
          label: 'ঘোষণা',
          color: Colors.indigo.shade700,
          icon: Icons.campaign_rounded,
        );
      case 'update':
        return (
          label: 'আপডেট',
          color: Colors.teal.shade700,
          icon: Icons.system_update_rounded,
        );
      default:
        return (
          label: 'প্রোমো',
          color: Colors.orange.shade800,
          icon: Icons.local_offer_rounded,
        );
    }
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
                      AdminStrings.notificationsTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'ব্যবহারকারীদের নোটিফিকেশন চ্যানেলে প্রোমো ও ঘোষণা পুশ করুন বা আবার পাঠান',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.lightBrown,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _showComposeOrRepushDialog(),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(AdminStrings.sendPushNotification),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<AdminNotificationModel>>(
            stream: widget.adminService.watchAdminNotifications(),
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

              final notifications = snapshot.data ?? [];
              if (notifications.isEmpty) {
                return const AdminEmptyView(
                  message: AdminStrings.noNotifications,
                  icon: Icons.notifications_none_rounded,
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: notifications.length,
                itemBuilder: (context, index) =>
                    _buildNotificationCard(notifications[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationCard(AdminNotificationModel notif) {
    final meta = _typeMeta(notif.type);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.surfaceWhite,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: notif.isActive
              ? meta.color.withValues(alpha: 0.35)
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
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: meta.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(meta.icon, color: meta.color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notif.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'সর্বশেষ পুশ: ${AdminFormatters.formatDateTime(notif.pushedAt ?? notif.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.lightBrown,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: notif.isActive,
                  activeThumbColor: Colors.green.shade700,
                  onChanged: (v) => widget.adminService
                      .toggleAdminNotificationActive(notif.id, v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              notif.message,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: meta.color.withValues(alpha: 0.12),
                  label: Text(
                    meta.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: meta.color,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'টার্গেট: ${_audienceLabel(notif.targetAudience)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (notif.promoCode != null)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.green.withValues(alpha: 0.12),
                    label: Text(
                      'কোড: ${notif.promoCode}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'পুশ: ${notif.pushCount} বার',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showComposeOrRepushDialog(existing: notif),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('আবার পুশ করুন'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
                  onPressed: () async {
                    await widget.adminService.deleteAdminNotification(notif.id);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(AdminStrings.notificationDeletedSuccess),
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
