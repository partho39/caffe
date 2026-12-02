import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../models/payment_request_model.dart';
import '../../services/billing/billing_service.dart';

class AdminPaymentRequestsScreen extends StatefulWidget {
  const AdminPaymentRequestsScreen({super.key});

  @override
  State<AdminPaymentRequestsScreen> createState() =>
      _AdminPaymentRequestsScreenState();
}

class _AdminPaymentRequestsScreenState
    extends State<AdminPaymentRequestsScreen> {
  final BillingService _billingService = BillingService();
  String _statusFilter = 'pending';
  String _searchQuery = '';
  final Set<String> _processingIds = {};

  Future<void> _handleApprove(PaymentRequestModel req) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('পেমেন্ট অনুমোদন করবেন?'),
        content: Text(
          'ইমেইল: ${req.userEmail}\n'
          'প্ল্যান: ${req.planId} (৳${req.amount})\n'
          'TrxID: ${req.trxId}\n'
          'প্রেরক: ${req.senderPhone}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('বাতিল'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Approve করুন', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _processingIds.add(req.id));
    try {
      await _billingService.approvePaymentRequest(req);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${req.userEmail}-এর প্রিমিয়াম চালু হয়েছে!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('সমস্যা হয়েছে: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(req.id));
    }
  }

  Future<void> _handleReject(PaymentRequestModel req) async {
    final reasonController = TextEditingController(text: 'TrxID বা টাকা মেলেনি');
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('পেমেন্ট বাতিল (Reject) করবেন?'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            labelText: 'বাতিলের কারণ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ফিরে যান'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reject করুন', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _processingIds.add(req.id));
    try {
      await _billingService.rejectPaymentRequest(
        req,
        reason: reasonController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('রিকোয়েস্ট বাতিল করা হয়েছে।'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('সমস্যা হয়েছে: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingIds.remove(req.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_billingService.isSuperAdmin) {
      return const Center(
        child: Text(
          'Access Denied',
          style: TextStyle(color: Colors.red, fontSize: 16),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'বিকাশ পেমেন্ট যাচাই ও অনুমোদন',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _filterChip('pending', 'Pending'),
              _filterChip('approved', 'Approved'),
              _filterChip('rejected', 'Rejected'),
              _filterChip('all', 'All'),
              SizedBox(
                width: 260,
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'TrxID, ইমেইল বা নম্বর খুঁজুন...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<List<PaymentRequestModel>>(
              stream: _billingService.watchAllPaymentRequests(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final all = snapshot.data ?? [];
                final filtered = all.where((r) {
                  if (_statusFilter != 'all' && r.status != _statusFilter) {
                    return false;
                  }
                  if (_searchQuery.isNotEmpty) {
                    return r.trxId.toLowerCase().contains(_searchQuery) ||
                        r.userEmail.toLowerCase().contains(_searchQuery) ||
                        r.senderPhone.toLowerCase().contains(_searchQuery);
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text(
                      'কোনো পেমেন্ট রিকোয়েস্ট পাওয়া যায়নি।',
                      style: TextStyle(color: AppTheme.lightBrown),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final req = filtered[index];
                    final isBusy = _processingIds.contains(req.id);
                    return _buildRequestCard(req, isBusy);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _statusFilter = value),
      selectedColor: AppTheme.primaryBrown,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.textDark,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildRequestCard(PaymentRequestModel req, bool isBusy) {
    Color statusColor = Colors.orange.shade700;
    if (req.status == 'approved') statusColor = Colors.green.shade700;
    if (req.status == 'rejected') statusColor = Colors.red.shade700;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${req.userName} (${req.userEmail})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    req.status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text('প্ল্যান: ${req.planId.toUpperCase()}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('পরিমাণ: ৳${req.amount}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: AppTheme.primaryBrown)),
                Text('প্রেরক: ${req.senderPhone}'),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: req.trxId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('TrxID কপি হয়েছে: ${req.trxId}')),
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'TrxID: ${req.trxId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE2136E),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy, size: 14, color: Color(0xFFE2136E)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'সময়: ${DateFormat('dd MMM yyyy, hh:mm a').format(req.createdAt)}',
              style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown),
            ),
            if (req.rejectReason != null && req.status == 'rejected')
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'কারণ: ${req.rejectReason}',
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
              ),
            if (req.status == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: isBusy ? null : () => _handleReject(req),
                    icon: const Icon(Icons.close, size: 16, color: Colors.red),
                    label: const Text('Reject', style: TextStyle(color: Colors.red)),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: isBusy ? null : () => _handleApprove(req),
                    icon: isBusy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check, size: 16),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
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
