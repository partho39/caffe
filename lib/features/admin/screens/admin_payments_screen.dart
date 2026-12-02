import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_theme.dart';
import '../admin_strings.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import '../widgets/admin_state_views.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key, required this.adminService});

  final AdminService adminService;

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  static const List<String> _statuses = ['pending', 'approved', 'rejected'];
  static const List<String> _tabLabels = [
    AdminStrings.tabPending,
    AdminStrings.tabApproved,
    AdminStrings.tabRejected,
  ];

  int _selectedTabIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<String> _processingIds = {};

  String get _currentStatus => _statuses[_selectedTabIndex];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleApprove(CafePaymentModel payment) async {
    if (!payment.isPending || _processingIds.contains(payment.requestId)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(AdminStrings.approveConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(AdminStrings.approveConfirmBody),
            const SizedBox(height: 12),
            Text(
              '${payment.userName ?? AdminStrings.unknownUser} (${payment.userEmail ?? payment.uid})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '${AdminFormatters.planDisplayName(payment.plan)} • ${AdminFormatters.formatTaka(payment.amount)}',
            ),
            Text('${AdminStrings.trxIdLabel}: ${payment.trxId}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AdminStrings.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AdminStrings.approve),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _processingIds.add(payment.requestId));
    try {
      await widget.adminService.approvePayment(payment);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.approveSuccess),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '$e',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(payment.requestId));
    }
  }

  Future<void> _handleReject(CafePaymentModel payment) async {
    if (!payment.isPending || _processingIds.contains(payment.requestId)) {
      return;
    }

    final reasonController =
        TextEditingController(text: 'TrxID বা টাকার পরিমাণ মেলেনি');
    String? errorText;

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(AdminStrings.rejectConfirmTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${payment.userEmail ?? payment.uid} • ${payment.trxId}',
                style: const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: AdminStrings.rejectReasonHint,
                  errorText: errorText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(AdminStrings.cancel),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.errorRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final val = reasonController.text.trim();
                if (val.isEmpty) {
                  setDialogState(() {
                    errorText = AdminStrings.rejectReasonRequired;
                  });
                  return;
                }
                Navigator.pop(ctx, val);
              },
              child: const Text(AdminStrings.reject),
            ),
          ],
        ),
      ),
    );

    reasonController.dispose();
    if (reason == null) return;

    setState(() => _processingIds.add(payment.requestId));
    try {
      await widget.adminService.rejectPayment(payment, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AdminStrings.rejectSuccess),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AdminService.isPermissionDenied(e)
                ? AdminStrings.permissionDenied
                : '$e',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(payment.requestId));
    }
  }

  List<CafePaymentModel> _filterList(List<CafePaymentModel> items) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((p) {
      return (p.userEmail ?? '').toLowerCase().contains(q) ||
          (p.userName ?? '').toLowerCase().contains(q) ||
          p.trxId.toLowerCase().contains(q) ||
          p.senderNumber.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopControls(),
        Expanded(
          child: StreamBuilder<List<CafePaymentModel>>(
            stream: widget.adminService.watchPaymentsByStatus(_currentStatus),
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

              final filtered = _filterList(snapshot.data ?? []);
              if (filtered.isEmpty) {
                return const AdminEmptyView(
                  message: AdminStrings.noPayments,
                  icon: Icons.payments_outlined,
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                itemBuilder: (context, index) =>
                    _buildPaymentCard(filtered[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopControls() {
    return Container(
      color: AppTheme.surfaceWhite,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          Row(
            children: List.generate(_tabLabels.length, (index) {
              final isSelected = _selectedTabIndex == index;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < 2 ? 8 : 0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedTabIndex = index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primaryBrown
                            : AppTheme.backgroundCream,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primaryBrown
                              : AppTheme.lightBrown.withValues(alpha: 0.25),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _tabLabels[index],
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : AppTheme.textDark,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: AdminStrings.paymentSearchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(CafePaymentModel payment) {
    final isProcessing = _processingIds.contains(payment.requestId);
    final statusColor = payment.status == 'approved'
        ? Colors.green.shade700
        : (payment.status == 'rejected'
            ? AppTheme.errorRed
            : Colors.orange.shade800);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppTheme.surfaceWhite,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppTheme.lightBrown.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        payment.userName ?? AdminStrings.unknownUser,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        payment.userEmail ?? payment.uid,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.lightBrown,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    payment.status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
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
                  backgroundColor: AppTheme.accentGold.withValues(alpha: 0.25),
                  label: Text(
                    '${AdminFormatters.planDisplayName(payment.plan)} • ${AdminFormatters.formatTaka(payment.amount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryBrown,
                    ),
                  ),
                ),
                if (payment.promoCode != null && payment.promoCode!.isNotEmpty)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: Colors.teal.withValues(alpha: 0.12),
                    label: Text(
                      'প্রোমো: ${payment.promoCode} (-${AdminFormatters.formatTaka(payment.discountAmount ?? 0)})',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.teal.shade800,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _DetailLine(
                    label: AdminStrings.trxIdLabel,
                    value: payment.trxId,
                  ),
                ),
                IconButton(
                  tooltip: 'TrxID কপি করুন',
                  icon: const Icon(Icons.copy_rounded,
                      size: 18, color: AppTheme.lightBrown),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: payment.trxId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('TrxID কপি হয়েছে: ${payment.trxId}'),
                      ),
                    );
                  },
                ),
              ],
            ),
            _DetailLine(
              label: AdminStrings.senderNumberLabel,
              value: payment.senderNumber,
            ),
            _DetailLine(
              label: AdminStrings.timeLabel,
              value: AdminFormatters.formatDateTime(payment.createdAt),
            ),
            if (payment.rejectReason != null &&
                payment.rejectReason!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${AdminStrings.rejectReasonLabel}: ${payment.rejectReason}',
                style: const TextStyle(
                  color: AppTheme.errorRed,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            if (payment.isPending) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorRed,
                        side: const BorderSide(color: AppTheme.errorRed),
                      ),
                      onPressed:
                          isProcessing ? null : () => _handleReject(payment),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text(AdminStrings.reject),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                      onPressed:
                          isProcessing ? null : () => _handleApprove(payment),
                      icon: isProcessing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: const Text(AdminStrings.approve),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.lightBrown,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
