import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth/auth_service.dart';
import '../../services/order/order_service.dart';
import '../../services/table/table_service.dart';
import '../../services/expense/expense_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../models/expense_model.dart';
import '../categories/categories_screen.dart';
import '../menu/menu_screen.dart';
import '../tables/tables_screen.dart';
import '../orders/orders_screen.dart';
import '../kitchen/kitchen_screen.dart';
import '../inventory/inventory_screen.dart';
import '../expenses/expenses_screen.dart';
import '../reports/reports_screen.dart';
import '../customers/customers_screen.dart';
import '../profile/settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool _isSidebarOpen = false;
  String _shopName = 'Coffee Manager';

  final AuthService _authService = AuthService();
  final OrderService _orderService = OrderService();
  final TableService _tableService = TableService();
  final ExpenseService _expenseService = ExpenseService();

  final List<String> _titles = [
    'Dashboard Overview',
    'Menu Management',
    'Categories',
    'Tables & QR',
    'Live Orders',
    'Kitchen Display',
    'Inventory',
    'Staff Management',
    'Expenses',
    'Reports',
    'Customers & Loyalty',
    'Shop Profile',
  ];

  @override
  void initState() {
    super.initState();
    _loadShopName();
  }

  Future<void> _loadShopName() async {
    String name = await ShopSettingsService.getShopName();
    setState(() {
      _shopName = name;
    });
  }

  Future<void> _printPosReceipt(OrderModel order) async {
    final doc = pw.Document();
    final shopName = await ShopSettingsService.getShopName();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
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
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  void _showTableOrdersControlDialog(List<TableModel> tables, List<OrderModel> orders) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Live Table Orders & Status Control'),
        content: SizedBox(
          width: 650,
          height: 500,
          child: ListView.builder(
            itemCount: tables.length,
            itemBuilder: (context, index) {
              final table = tables[index];
              final tableOrders = orders
                  .where((o) => o.tableNumber == table.tableNumber && o.status != 'completed')
                  .toList();
              bool isOccupied = table.status == 'occupied' || tableOrders.isNotEmpty;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: isOccupied ? Colors.red.withOpacity(0.05) : Colors.green.withOpacity(0.05),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isOccupied ? Colors.red.withOpacity(0.3) : Colors.green.withOpacity(0.3),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.table_restaurant,
                        size: 32,
                        color: isOccupied ? Colors.red : Colors.green,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${table.name} • ${isOccupied ? (table.currentCustomerName ?? 'Occupied') : 'Available'}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            if (tableOrders.isEmpty)
                              const Text('No active orders', style: TextStyle(color: AppTheme.lightBrown, fontSize: 13))
                            else
                              ...tableOrders.map((o) => Text(
                                    'Order: Tk ${o.totalPrice.toStringAsFixed(0)} • Status: ${o.status.toUpperCase()} • Payment: ${o.paymentStatus.toUpperCase()}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryBrown),
                                  )),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (tableOrders.isNotEmpty)
                            ElevatedButton.icon(
                              onPressed: () async {
                                for (var o in tableOrders) {
                                  await _orderService.updateOrderStatus(o.id, 'completed');
                                  await _orderService.updatePaymentStatus(o.id, 'paid');
                                }
                                await _tableService.releaseTable(table.id);
                                if (context.mounted) Navigator.pop(context);
                                setState(() {});
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                              icon: const Icon(Icons.check_circle, size: 16),
                              label: const Text('Complete & Clear', style: TextStyle(fontSize: 11)),
                            ),
                          if (isOccupied && tableOrders.isEmpty)
                            TextButton.icon(
                              onPressed: () async {
                                await _tableService.releaseTable(table.id);
                                if (context.mounted) Navigator.pop(context);
                                setState(() {});
                              },
                              icon: const Icon(Icons.lock_open, size: 16, color: Colors.red),
                              label: const Text('Release', style: TextStyle(color: Colors.red)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      body: Stack(
        children: [
          // Main Content Area (Takes full screen without shifting)
          Positioned.fill(
            child: Column(
              children: [
                // Professional Top Header with Toggle Menu Button
                Container(
                  height: 75,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.backgroundCream,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: IconButton(
                                icon: Icon(
                                  _isSidebarOpen ? Icons.menu_open_rounded : Icons.menu_rounded,
                                  color: AppTheme.primaryBrown,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isSidebarOpen = !_isSidebarOpen;
                                  });
                                },
                                tooltip: 'Toggle Sidebar Menu',
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                _titles[_selectedIndex],
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textDark,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundCream,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.notifications_outlined, color: AppTheme.primaryBrown),
                              onPressed: () {},
                            ),
                          ),
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.accentGold, width: 2),
                            ),
                            child: const CircleAvatar(
                              backgroundColor: AppTheme.primaryBrown,
                              child: Text('A', style: TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Body View
                Expanded(
                  child: Container(
                    color: AppTheme.backgroundCream,
                    child: _buildSelectedView(),
                  ),
                ),
              ],
            ),
          ),

          // Semi-transparent backdrop when sidebar is open
          if (_isSidebarOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _isSidebarOpen = false;
                  });
                },
                child: Container(
                  color: Colors.black.withOpacity(0.4),
                ),
              ),
            ),

          // Floating Overlay Sidebar (Slides over without shifting main screen)
          if (_isSidebarOpen)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 270,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryBrown,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 20,
                      offset: Offset(4, 0),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentGold,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.coffee, color: AppTheme.primaryBrown, size: 28),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 150,
                                child: Text(
                                  _shopName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Colors.white24, height: 1, indent: 16, endIndent: 16),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                        children: [
                          _buildNavItem(0, Icons.dashboard_rounded, 'Dashboard'),
                          _buildNavItem(1, Icons.restaurant_menu_rounded, 'Menu Items'),
                          _buildNavItem(2, Icons.category_rounded, 'Categories'),
                          _buildNavItem(3, Icons.table_restaurant_rounded, 'Tables & QR'),
                          _buildNavItem(4, Icons.list_alt_rounded, 'Live Orders'),
                          _buildNavItem(5, Icons.kitchen_rounded, 'Kitchen Display'),
                          _buildNavItem(6, Icons.inventory_2_rounded, 'Inventory'),
                          _buildNavItem(7, Icons.people_alt_rounded, 'Staff Management'),
                          _buildNavItem(8, Icons.receipt_long_rounded, 'Expenses'),
                          _buildNavItem(9, Icons.bar_chart_rounded, 'Reports'),
                          _buildNavItem(10, Icons.card_giftcard_rounded, 'Loyalty & Customers'),
                          _buildNavItem(11, Icons.store_rounded, 'Shop Profile'),
                        ],
                      ),
                    ),
                    const Divider(color: Colors.white24, height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          leading: const Icon(Icons.logout_rounded, color: Colors.white70),
                          title: const Text('Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                          onTap: () async {
                            await _authService.signOut();
                            if (context.mounted) {
                              context.go('/login');
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    bool isSelected = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: isSelected ? AppTheme.accentGold : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? AppTheme.primaryBrown : Colors.white70,
          size: 22,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppTheme.primaryBrown : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 14,
          ),
        ),
        onTap: () {
          setState(() {
            _selectedIndex = index;
            _isSidebarOpen = false;
          });
          if (index == 11) {
            _loadShopName();
          }
        },
      ),
    );
  }

  Widget _buildSelectedView() {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardOverview();
      case 1:
        return const MenuScreen();
      case 2:
        return const CategoriesScreen();
      case 3:
        return const TablesScreen();
      case 4:
        return const OrdersScreen();
      case 5:
        return const KitchenScreen();
      case 6:
        return const InventoryScreen();
      case 8:
        return const ExpensesScreen();
      case 9:
        return const ReportsScreen();
      case 10:
        return const CustomersScreen();
      case 11:
        return const SettingsScreen();
      default:
        return Center(
          child: Text(
            '${_titles[_selectedIndex]} Module Coming Soon',
            style: const TextStyle(fontSize: 18, color: AppTheme.lightBrown),
          ),
        );
    }
  }

  Widget _buildDashboardOverview() {
    return StreamBuilder<List<OrderModel>>(
      stream: _orderService.getOrders(),
      builder: (context, orderSnapshot) {
        return StreamBuilder<List<TableModel>>(
          stream: _tableService.getTables(),
          builder: (context, tableSnapshot) {
            return StreamBuilder<List<ExpenseModel>>(
              stream: _expenseService.getExpenses(),
              builder: (context, expenseSnapshot) {
                final orders = orderSnapshot.data ?? [];
                final tables = tableSnapshot.data ?? [];
                final expenses = expenseSnapshot.data ?? [];

                double totalSalesToday = 0.0;
                int activeOrdersCount = 0;

                for (var o in orders) {
                  if (o.status == 'completed' || o.status == 'delivered') {
                    totalSalesToday += o.totalPrice;
                  }
                  if (o.status == 'pending' || o.status == 'cooking' || o.status == 'ready') {
                    activeOrdersCount++;
                  }
                }

                int occupiedTablesCount = tables.where((t) => t.status == 'occupied').length;

                double totalExpenses = 0.0;
                for (var e in expenses) {
                  totalExpenses += e.amount;
                }

                final activeOrdersList = orders.where((o) => o.status != 'completed').toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(28.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Responsive Hero Greeting Banner
                      LayoutBuilder(
                        builder: (context, constraints) {
                          bool isWide = constraints.maxWidth > 650;

                          List<Widget> bannerContent = [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome to $_shopName ☕',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Here is your live coffee shop performance overview today.',
                                  style: TextStyle(fontSize: 13, color: AppTheme.accentGold),
                                ),
                              ],
                            ),
                            if (!isWide) const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.accentGold.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: AppTheme.accentGold, width: 1),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.fiber_manual_record, color: Colors.greenAccent, size: 12),
                                  SizedBox(width: 8),
                                  Text(
                                    'System Online',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ];

                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF4A3B32), Color(0xFF2C221E)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryBrown.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: isWide
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: bannerContent,
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: bannerContent,
                                  ),
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                      const Text(
                        'Key Metrics (Click Active Orders or Tables to Control)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          double availableWidth = constraints.maxWidth;
                          int crossAxisCount = availableWidth > 950 ? 4 : (availableWidth > 500 ? 2 : 1);
                          double cardWidth = (availableWidth - (crossAxisCount - 1) * 20) / crossAxisCount;

                          return Wrap(
                            spacing: 20,
                            runSpacing: 20,
                            children: [
                              SizedBox(
                                width: cardWidth > 200 ? cardWidth : availableWidth,
                                child: _buildStatCard(
                                  'Total Revenue',
                                  'Tk ${totalSalesToday.toStringAsFixed(0)}',
                                  Icons.trending_up_rounded,
                                  Colors.green,
                                  const Color(0xFFE8F5E9),
                                  null,
                                ),
                              ),
                              SizedBox(
                                width: cardWidth > 200 ? cardWidth : availableWidth,
                                child: _buildStatCard(
                                  'Active Orders',
                                  '$activeOrdersCount',
                                  Icons.list_alt_rounded,
                                  Colors.orange,
                                  const Color(0xFFFFF3E0),
                                  () => _showTableOrdersControlDialog(tables, orders),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth > 200 ? cardWidth : availableWidth,
                                child: _buildStatCard(
                                  'Occupied Tables',
                                  '$occupiedTablesCount / ${tables.length}',
                                  Icons.table_restaurant_rounded,
                                  Colors.blue,
                                  const Color(0xFFE3F2FD),
                                  () => _showTableOrdersControlDialog(tables, orders),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth > 200 ? cardWidth : availableWidth,
                                child: _buildStatCard(
                                  'Total Expenses',
                                  'Tk ${totalExpenses.toStringAsFixed(0)}',
                                  Icons.account_balance_wallet_rounded,
                                  Colors.red,
                                  const Color(0xFFFFEBEE),
                                  null,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Live Orders Feed & Control',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textDark,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _selectedIndex = 4; // Switch to Live Orders
                              });
                            },
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      activeOrdersList.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceWhite,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.withOpacity(0.12)),
                              ),
                              child: const Center(
                                child: Text(
                                  'No active orders right now ☕',
                                  style: TextStyle(color: AppTheme.lightBrown),
                                ),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: activeOrdersList.take(5).length,
                              itemBuilder: (context, index) {
                                final order = activeOrdersList[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: AppTheme.accentGold,
                                          child: Text('${order.tableNumber}',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.primaryBrown)),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Table ${order.tableNumber} • ${order.customerName}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold, fontSize: 16),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Status: ${order.status.toUpperCase()} • Payment: ${order.paymentStatus.toUpperCase()}',
                                                style: const TextStyle(
                                                    color: AppTheme.lightBrown, fontSize: 13),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          'Tk ${order.totalPrice.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                            color: AppTheme.primaryBrown,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        ElevatedButton.icon(
                                          onPressed: () => _printPosReceipt(order),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.accentGold,
                                            foregroundColor: AppTheme.primaryBrown,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            minimumSize: const Size(0, 30),
                                          ),
                                          icon: const Icon(Icons.print, size: 14),
                                          label: const Text('Print', style: TextStyle(fontSize: 11)),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color, Color bgColor, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: onTap != null ? color.withOpacity(0.5) : Colors.grey.withOpacity(0.12),
            width: onTap != null ? 1.5 : 1,
          ),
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
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.lightBrown,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (onTap != null)
                  Icon(Icons.touch_app_rounded, color: color.withOpacity(0.6), size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
