import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../services/order/order_service.dart';
import '../../services/settings/shop_settings_service.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final OrderService _orderService = OrderService();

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
                  child: pw.Text('COMPLETED ORDER HISTORY RECEIPT', style: const pw.TextStyle(fontSize: 9)),
                ),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('Table: Table ${order.tableNumber}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.Text('Customer: ${order.customerName}', style: const pw.TextStyle(fontSize: 11)),
                pw.Text('Time: ${order.createdAt.toLocal().toString().split('.')[0]}', style: const pw.TextStyle(fontSize: 9)),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('ITEMS', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                ...order.items.map((item) => pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          child: pw.Text('${item.name} x${item.quantity}', style: const pw.TextStyle(fontSize: 9)),
                        ),
                        pw.Text('Tk ${(item.price * item.quantity).toStringAsFixed(0)}', style: const pw.TextStyle(fontSize: 9)),
                      ],
                    )),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Tk ${order.totalPrice.toStringAsFixed(0)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Center(child: pw.Text('*** PAID & COMPLETED ***', style: const pw.TextStyle(fontSize: 9))),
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
          const Text(
            'Completed Order History',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<List<OrderModel>>(
              stream: _orderService.getOrders(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final orders = snapshot.data ?? [];
                final completedOrders = orders.where((o) => o.status == 'completed' || o.status == 'delivered').toList();

                if (completedOrders.isEmpty) {
                  return const Center(
                    child: Text(
                      'No completed order history found.',
                      style: TextStyle(color: AppTheme.lightBrown, fontSize: 16),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: completedOrders.length,
                  itemBuilder: (context, index) {
                    final order = completedOrders[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.green.withOpacity(0.1),
                              child: const Icon(Icons.check_circle, color: Colors.green),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Table ${order.tableNumber} • ${order.customerName}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Completed at: ${order.createdAt.toLocal().toString().split('.')[0]}',
                                    style: const TextStyle(color: AppTheme.lightBrown, fontSize: 12),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Items: ${order.items.map((i) => '${i.name} (${i.quantity})').join(', ')}',
                                    style: const TextStyle(color: AppTheme.textDark, fontSize: 13),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Tk ${order.totalPrice.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppTheme.primaryBrown,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _printPosReceipt(order),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.accentGold,
                                    foregroundColor: AppTheme.primaryBrown,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    minimumSize: const Size(0, 30),
                                  ),
                                  icon: const Icon(Icons.print, size: 14),
                                  label: const Text('Print', style: TextStyle(fontSize: 11)),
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
}
