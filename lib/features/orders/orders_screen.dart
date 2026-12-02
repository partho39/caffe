import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../models/table_request_model.dart';
import '../../services/order/order_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../services/table/table_request_service.dart';
import '../../services/utils/pdf_font_helper.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final OrderService _orderService = OrderService();
  final TableRequestService _tableRequestService = TableRequestService();
  final TextEditingController _searchController = TextEditingController();
  String _statusFilter = 'all';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _printPosReceipt(OrderModel order) async {
    final shopName = await ShopSettingsService.getShopName();
    final doc = await PdfFontHelper.buildPosReceiptPdf(order, shopName);

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  Future<void> _confirmCancelOrder(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Order'),
        content: Text('Are you sure you want to cancel the order for Table ${order.tableNumber} (${order.customerName})? This will also release the table.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel Order'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _orderService.cancelPendingOrder(order);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order cancelled and table released!'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              bool isWide = constraints.maxWidth > 500;

              Widget titleWidget = const Text(
                'Live Orders Management',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              );

              Widget dropdownWidget = Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: DropdownButton<String>(
                  value: _statusFilter,
                  underline: const SizedBox(),
                  isDense: true,
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All')),
                    DropdownMenuItem(value: 'pending', child: Text('Pending')),
                    DropdownMenuItem(value: 'accepted', child: Text('Accepted')),
                    DropdownMenuItem(value: 'cooking', child: Text('Cooking')),
                    DropdownMenuItem(value: 'ready', child: Text('Ready')),
                    DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                    DropdownMenuItem(value: 'completed', child: Text('Complete')),
                    DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _statusFilter = val;
                      });
                    }
                  },
                ),
              );

              return isWide
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        titleWidget,
                        dropdownWidget,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleWidget,
                        const SizedBox(height: 12),
                        dropdownWidget,
                      ],
                    );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'কাস্টমারের নাম বা টেবিল নম্বর দিয়ে খুঁজুন...',
              hintStyle: const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
              prefixIcon: const Icon(Icons.search, size: 19, color: AppTheme.lightBrown),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          StreamBuilder<List<TableRequestModel>>(
            stream: _tableRequestService.getPendingRequests(),
            builder: (context, reqSnapshot) {
              final reqs = reqSnapshot.data ?? [];
              if (reqs.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade400),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.notifications_active, color: Colors.orange, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Table Service Requests (${reqs.length})',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: reqs.map((req) {
                        return Chip(
                          backgroundColor: Colors.white,
                          avatar: Icon(
                            req.requestType == 'water'
                                ? Icons.water_drop
                                : req.requestType == 'request_bill'
                                    ? Icons.receipt_long
                                    : Icons.room_service,
                            size: 16,
                            color: AppTheme.primaryBrown,
                          ),
                          label: Text(
                            '${req.tableName}: ${req.label}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                          deleteIcon: const Icon(Icons.check_circle, color: Colors.green, size: 18),
                          onDeleted: () => _tableRequestService.resolveRequest(req.id),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: StreamBuilder<List<OrderModel>>(
              stream: _orderService.getOrders(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No orders found.'));
                }

                var orders = snapshot.data!;
                // Exclude completed, delivered or cancelled orders from live orders management
                orders = orders.where((o) => o.status != 'completed' && o.status != 'delivered' && o.status != 'cancelled').toList();

                if (_statusFilter != 'all') {
                  orders = orders.where((o) => o.status == _statusFilter).toList();
                }

                if (_searchQuery.isNotEmpty) {
                  orders = orders.where((o) {
                    return o.customerName.toLowerCase().contains(_searchQuery) ||
                        o.tableNumber.toString().contains(_searchQuery) ||
                        'table ${o.tableNumber}'.contains(_searchQuery);
                  }).toList();
                }

                if (orders.isEmpty) {
                  return const Center(child: Text('No orders match this filter.'));
                }

                return ListView.builder(
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Table ${order.tableNumber}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: AppTheme.primaryBrown,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '(${order.customerName})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        color: AppTheme.textDark,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(order.status).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    order.status.toUpperCase(),
                                    style: TextStyle(
                                      color: _getStatusColor(order.status),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            const Text(
                              'Ordered Items:',
                              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.lightBrown),
                            ),
                            const SizedBox(height: 6),
                            ...order.items.map((item) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '• ${item.name} x ${item.quantity}',
                                              style: const TextStyle(fontSize: 14),
                                            ),
                                            if (item.customizationSummary.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 10),
                                                child: Text(
                                                  item.customizationSummary,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppTheme.lightBrown,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '৳${(item.price * item.quantity).toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                )),
                            if (order.orderNote != null && order.orderNote!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Note: ${order.orderNote}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: Colors.deepOrange,
                                ),
                              ),
                            ],
                            const Divider(height: 20),
                            Wrap(
                              spacing: 16,
                              runSpacing: 12,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (order.discountAmount > 0)
                                      Text(
                                        'Discount${order.promoCode != null ? ' (${order.promoCode})' : ''}: -৳${order.discountAmount.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    Text(
                                      'Total: ৳${order.totalPrice.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: AppTheme.primaryBrown,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Payment: ${order.paymentMethod.toUpperCase()} • ${order.paymentStatus.toUpperCase()}',
                                      style: TextStyle(
                                        color: order.paymentStatus == 'paid'
                                            ? Colors.green
                                            : Colors.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () => _printPosReceipt(order),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.accentGold,
                                        foregroundColor: AppTheme.primaryBrown,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                      ),
                                      icon: const Icon(Icons.print, size: 16),
                                      label: const Text('Print',
                                          style: TextStyle(fontSize: 11)),
                                    ),
                                    if (order.paymentStatus == 'cash_due')
                                      ElevatedButton(
                                        onPressed: () => _orderService
                                            .updatePaymentStatus(order.id, 'paid'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.green,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                        ),
                                        child: const Text('Mark Paid',
                                            style: TextStyle(fontSize: 12)),
                                      ),
                                    OutlinedButton.icon(
                                      onPressed: () => _confirmCancelOrder(order),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red,
                                        side: const BorderSide(color: Colors.red),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                      ),
                                      icon: const Icon(Icons.cancel_outlined, size: 16),
                                      label: const Text('Cancel',
                                          style: TextStyle(fontSize: 11)),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: AppTheme.lightBrown.withOpacity(0.4)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: DropdownButton<String>(
                                        value: order.status,
                                        underline: const SizedBox(),
                                        isDense: true,
                                        items: const [
                                          DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                          DropdownMenuItem(value: 'accepted', child: Text('Accepted')),
                                          DropdownMenuItem(value: 'cooking', child: Text('Cooking')),
                                          DropdownMenuItem(value: 'ready', child: Text('Ready')),
                                          DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                                          DropdownMenuItem(value: 'completed', child: Text('Complete')),
                                          DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                                        ],
                                        onChanged: (val) {
                                          if (val != null) {
                                            _orderService.updateOrderStatus(order.id, val);
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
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

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.amber;
      case 'cooking':
        return Colors.blue;
      case 'ready':
        return Colors.purple;
      case 'delivered':
        return Colors.indigo;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}
