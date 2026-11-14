import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../services/order/order_service.dart';
import '../../services/settings/shop_settings_service.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final OrderService _orderService = OrderService();
  String _statusFilter = 'all';

  Future<void> _printPosReceipt(OrderModel order) async {
    final doc = pw.Document();
    final shopName = await ShopSettingsService.getShopName();
    final bengaliFont = await PdfGoogleFonts.notoSansBengaliRegular();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Theme(
            data: pw.ThemeData.withFont(base: bengaliFont),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    shopName,
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text('CASH RECEIPT / POS',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('Table: Table ${order.tableNumber}',
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text('Customer: ${order.customerName}',
                    style: const pw.TextStyle(fontSize: 12)),
                pw.Text(
                    'Time: ${order.createdAt.toLocal().toString().split('.')[0]}',
                    style: const pw.TextStyle(fontSize: 10)),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('ITEMS',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                ...order.items.map((item) => pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          child: pw.Text('${item.name} x${item.quantity}',
                              style: const pw.TextStyle(fontSize: 10)),
                        ),
                        pw.Text('Tk ${(item.price * item.quantity).toStringAsFixed(0)}',
                            style: const pw.TextStyle(fontSize: 10)),
                      ],
                    )),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('TOTAL:',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Tk ${order.totalPrice.toStringAsFixed(0)}',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Text('Payment: ${order.paymentStatus.toUpperCase()}',
                    style: const pw.TextStyle(fontSize: 10)),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Center(
                  child: pw.Text('Thank you for dining with us!',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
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
          const SizedBox(height: 24),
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
                // Exclude completed or delivered orders from live orders management
                orders = orders.where((o) => o.status != 'completed' && o.status != 'delivered').toList();

                if (_statusFilter != 'all') {
                  orders = orders.where((o) => o.status == _statusFilter).toList();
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
                                    children: [
                                      Text(
                                        '• ${item.name} x ${item.quantity}',
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                      Text(
                                        '৳${(item.price * item.quantity).toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                )),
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
                                      'Payment: ${order.paymentStatus.toUpperCase()}',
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
