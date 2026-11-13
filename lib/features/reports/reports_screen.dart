import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../models/expense_model.dart';
import '../../services/order/order_service.dart';
import '../../services/expense/expense_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final OrderService _orderService = OrderService();
  final ExpenseService _expenseService = ExpenseService();

  @override
  Widget build(BuildContext context) {
    return Padding(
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

              final orders = orderSnapshot.data ?? [];
              final expenses = expenseSnapshot.data ?? [];

              double totalSales = 0.0;
              for (var order in orders) {
                if (order.status == 'completed' || order.status == 'delivered') {
                  totalSales += order.totalPrice;
                }
              }

              double totalExpenses = 0.0;
              for (var exp in expenses) {
                totalExpenses += exp.amount;
              }

              double netProfit = totalSales - totalExpenses;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Financial Reports & Analytics',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      double availableWidth = constraints.maxWidth;
                      int crossAxisCount = availableWidth > 900 ? 3 : (availableWidth > 500 ? 2 : 1);
                      double cardWidth = (availableWidth - (crossAxisCount - 1) * 16) / crossAxisCount;

                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          SizedBox(
                            width: cardWidth > 220 ? cardWidth : availableWidth,
                            height: 140,
                            child: _buildReportCard(
                              'Total Revenue (Sales)',
                              '৳${totalSales.toStringAsFixed(0)}',
                              Icons.trending_up,
                              Colors.green,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth > 220 ? cardWidth : availableWidth,
                            height: 140,
                            child: _buildReportCard(
                              'Total Expenses',
                              '৳${totalExpenses.toStringAsFixed(0)}',
                              Icons.trending_down,
                              Colors.red,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth > 220 ? cardWidth : availableWidth,
                            height: 140,
                            child: _buildReportCard(
                              'Net Profit',
                              '৳${netProfit.toStringAsFixed(0)}',
                              Icons.account_balance_wallet,
                              netProfit >= 0 ? Colors.blue : Colors.orange,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Recent Completed Orders Breakdown',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.builder(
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
              fontSize: 24,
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
