import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../models/expense_model.dart';
import '../../services/billing/billing_service.dart';
import '../../services/order/order_service.dart';
import '../../services/expense/expense_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../services/utils/pdf_font_helper.dart';
import '../../shared/widgets/pro_feature_gate.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final OrderService _orderService = OrderService();
  final ExpenseService _expenseService = ExpenseService();
  String _timeFilter = 'all'; // 'all', 'today', 'month'

  Future<void> _exportFinancialReportPdf(double totalSales, double totalExpenses, double netProfit, int totalOrdersCount, List<OrderModel> orders) async {
    final doc = pw.Document();
    final shopName = await ShopSettingsService.getShopName();
    final theme = await PdfFontHelper.getBengaliTheme();
    final shopImg = await PdfFontHelper.renderTextImageIfBengali(
      shopName.toUpperCase(),
      fontSize: 22,
      isBold: true,
      maxWidth: 400,
      textAlign: TextAlign.center,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Theme(
              data: theme,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Center(
                    child: PdfFontHelper.textWidget(
                      shopName.toUpperCase(),
                      preRendered: shopImg,
                      fontSize: 22,
                      isBold: true,
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Center(
                    child: pw.Text('FINANCIAL PERFORMANCE REPORT', style: const pw.TextStyle(fontSize: 12)),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Total Revenue: ৳${totalSales.toStringAsFixed(0)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Total Expenses: ৳${totalExpenses.toStringAsFixed(0)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Net Profit: ৳${netProfit.toStringAsFixed(0)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue)),
                      pw.Text('Completed Orders: $totalOrdersCount', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.SizedBox(height: 20),
                  pw.Divider(),
                  pw.SizedBox(height: 10),
                  pw.Text('Recent Orders Breakdown:', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 10),
                  ...orders.take(20).map((o) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 6),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Table ${o.tableNumber} - ${o.customerName} (${o.status.toUpperCase()})', style: const pw.TextStyle(fontSize: 10)),
                            pw.Text('৳${o.totalPrice.toStringAsFixed(0)}', style: const pw.TextStyle(fontSize: 10)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: StreamBuilder<List<OrderModel>>(
        stream: _orderService.getOrders(),
        builder: (context, orderSnapshot) {
          return StreamBuilder<List<ExpenseModel>>(
            stream: _expenseService.getExpenses(),
            builder: (context, expenseSnapshot) {
              if (orderSnapshot.connectionState == ConnectionState.waiting ||
                  expenseSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final now = DateTime.now();
              final allOrders = orderSnapshot.data ?? [];
              final allExpenses = expenseSnapshot.data ?? [];

              // Filter by time
              final orders = allOrders.where((o) {
                if (_timeFilter == 'today') {
                  return o.createdAt.year == now.year && o.createdAt.month == now.month && o.createdAt.day == now.day;
                } else if (_timeFilter == 'month') {
                  return o.createdAt.year == now.year && o.createdAt.month == now.month;
                }
                return true;
              }).toList();

              final expenses = allExpenses.where((e) {
                if (_timeFilter == 'today') {
                  return e.date.year == now.year && e.date.month == now.month && e.date.day == now.day;
                } else if (_timeFilter == 'month') {
                  return e.date.year == now.year && e.date.month == now.month;
                }
                return true;
              }).toList();

              double totalSales = 0.0;
              int completedOrdersCount = 0;
              for (var order in orders) {
                if (order.status == 'completed' || order.status == 'delivered') {
                  totalSales += order.totalPrice;
                  completedOrdersCount++;
                }
              }

              double totalExpenses = 0.0;
              for (var exp in expenses) {
                totalExpenses += exp.amount;
              }

              double netProfit = totalSales - totalExpenses;
              double avgOrderValue = completedOrdersCount > 0 ? totalSales / completedOrdersCount : 0.0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      const Text(
                        'Financial Reports & Analytics',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceWhite,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.withOpacity(0.3)),
                            ),
                            child: DropdownButton<String>(
                              value: _timeFilter,
                              underline: const SizedBox(),
                              isDense: true,
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All Time')),
                                DropdownMenuItem(value: 'today', child: Text('Today')),
                                DropdownMenuItem(value: 'month', child: Text('This Month')),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _timeFilter = val;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () {
                              if (!BillingService().isProActive) {
                                ProFeatureGate.showUpgradeDialog(
                                  context,
                                  title: 'PDF রিপোর্ট (প্রো ফিচার)',
                                  message:
                                      'ফিন্যান্সিয়াল রিপোর্ট PDF আকারে এক্সপোর্ট করতে প্রো প্ল্যান প্রয়োজন।',
                                );
                                return;
                              }
                              _exportFinancialReportPdf(totalSales, totalExpenses, netProfit, completedOrdersCount, orders);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryBrown,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            icon: Icon(
                              BillingService().isProActive ? Icons.picture_as_pdf : Icons.lock,
                              size: 16,
                            ),
                            label: const Text('Export PDF', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      double availableWidth = constraints.maxWidth;
                      int crossAxisCount = availableWidth > 900 ? 4 : (availableWidth > 500 ? 2 : 1);
                      double cardWidth = (availableWidth - (crossAxisCount - 1) * 16) / crossAxisCount;

                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          SizedBox(
                            width: cardWidth > 200 ? cardWidth : availableWidth,
                            height: 130,
                            child: _buildReportCard(
                              'Total Revenue',
                              '৳${totalSales.toStringAsFixed(0)}',
                              Icons.trending_up,
                              Colors.green,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth > 200 ? cardWidth : availableWidth,
                            height: 130,
                            child: _buildReportCard(
                              'Total Expenses',
                              '৳${totalExpenses.toStringAsFixed(0)}',
                              Icons.trending_down,
                              Colors.red,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth > 200 ? cardWidth : availableWidth,
                            height: 130,
                            child: _buildReportCard(
                              'Net Profit',
                              '৳${netProfit.toStringAsFixed(0)}',
                              Icons.account_balance_wallet,
                              netProfit >= 0 ? Colors.blue : Colors.orange,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth > 200 ? cardWidth : availableWidth,
                            height: 130,
                            child: _buildReportCard(
                              'Avg Order Value',
                              '৳${avgOrderValue.toStringAsFixed(0)}',
                              Icons.analytics,
                              AppTheme.primaryBrown,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Orders Breakdown',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  orders.isEmpty
                      ? const Center(child: Padding(
                          padding: EdgeInsets.all(32.0),
                          child: Text('No orders found for this period.'),
                        ))
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: orders.length,
                          itemBuilder: (context, index) {
                            final order = orders[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text('Table ${order.tableNumber} - ${order.customerName}'),
                                subtitle: Text('Status: ${order.status.toUpperCase()} • Time: ${order.createdAt.toLocal().toString().split('.')[0]}'),
                                trailing: Text(
                                  '৳${order.totalPrice.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppTheme.primaryBrown,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildReportCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 13, color: AppTheme.lightBrown, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, color: color, size: 24),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
