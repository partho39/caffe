import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth/auth_service.dart';
import '../../services/order/order_service.dart';
import '../../services/table/table_service.dart';
import '../../services/expense/expense_service.dart';
import '../../services/customer/customer_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../services/utils/pdf_font_helper.dart';
import '../../services/utils/sound_service.dart';
import '../../shared/widgets/app_update_dialog.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../models/expense_model.dart';
import '../../models/customer_model.dart';
import '../categories/categories_screen.dart';
import '../menu/menu_screen.dart';
import '../tables/tables_screen.dart';
import '../orders/orders_screen.dart';
import '../orders/order_history_screen.dart';
import '../kitchen/kitchen_screen.dart';
import '../inventory/inventory_screen.dart';
import '../expenses/expenses_screen.dart';
import '../reports/reports_screen.dart';
import '../customers/customers_screen.dart';
import '../promos/promo_codes_screen.dart';
import '../profile/settings_screen.dart';
import '../profile/subscription_screen.dart';
import '../profile/user_support_screen.dart';
import '../admin/models/admin_models.dart';
import '../../core/config/subscription_config.dart';
import '../../services/billing/billing_service.dart';
import '../../services/notification/notification_channel_service.dart';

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
  final CustomerService _customerService = CustomerService();

  final List<String> _titles = [
    'Dashboard',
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
    'Order History',
    'Promo Codes & Discounts',
    'Support & Help',
  ];

  final BillingService _billingService = BillingService();
  final NotificationChannelService _notificationChannelService =
      NotificationChannelService();

  StreamSubscription<List<OrderModel>>? _orderNotifSub;
  StreamSubscription<AdminNotificationModel>? _adminPushSub;
  final Set<String> _knownOrderIds = {};
  bool _isFirstOrderSnapshot = true;
  bool _soundEnabled = true;
  int _activeNotificationCount = 0;
  OrderModel? _latestNewOrder;

  @override
  void initState() {
    super.initState();
    _loadShopName();
    _billingService.addListener(_onBillingChanged);
    _notificationChannelService.addListener(_onAdminNotificationsChanged);
    _startOrderNotificationListener();
    _startAdminPushNotificationListener();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppUpdateChecker.checkAndShowUpdate(context);
    });
  }

  void _startAdminPushNotificationListener() {
    _adminPushSub =
        _notificationChannelService.onIncomingPush.listen((notif) {
      if (!mounted) return;
      if (_soundEnabled) {
        SoundService.playNotificationSound();
      }
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.primaryBrown,
          duration: const Duration(seconds: 6),
          content: Row(
            children: [
              const Icon(Icons.campaign_rounded, color: AppTheme.accentGold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  notif.promoCode != null
                      ? '${notif.title} • কোড: ${notif.promoCode}'
                      : '${notif.title}: ${notif.message}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: notif.promoCode != null ? 'কোড নিন' : 'দেখুন',
            textColor: AppTheme.accentGold,
            onPressed: () {
              _notificationChannelService.markAsRead(notif);
              if (notif.promoCode != null) {
                _openSubscriptionWithPromo(notif.promoCode!);
              } else {
                _showNotificationsDialog(initialTab: 1);
              }
            },
          ),
        ),
      );
    });
  }

  void _openSubscriptionWithPromo(String promoCode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionScreen(initialPromoCode: promoCode),
      ),
    );
  }

  void _onAdminNotificationsChanged() {
    if (mounted) setState(() {});
  }

  void _startOrderNotificationListener() {
    _orderNotifSub = _orderService.getOrders().listen((orders) {
      final activeCount = orders
          .where((o) =>
              o.status == 'pending' || o.status == 'cooking' || o.status == 'ready')
          .length;

      if (_isFirstOrderSnapshot) {
        _knownOrderIds.addAll(orders.map((o) => o.id));
        _isFirstOrderSnapshot = false;
        if (mounted) {
          setState(() => _activeNotificationCount = activeCount);
        }
        return;
      }

      final newlyArrived = orders
          .where((o) => !_knownOrderIds.contains(o.id) && o.status == 'pending')
          .toList();

      _knownOrderIds.addAll(orders.map((o) => o.id));

      if (!mounted) return;
      setState(() {
        _activeNotificationCount = activeCount;
        if (newlyArrived.isNotEmpty) {
          _latestNewOrder = newlyArrived.first;
        }
      });

      if (newlyArrived.isNotEmpty) {
        if (_soundEnabled) {
          SoundService.playNotificationSound();
        }
        final first = newlyArrived.first;
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.primaryBrown,
            duration: const Duration(seconds: 5),
            content: Row(
              children: [
                const Icon(Icons.notifications_active, color: AppTheme.accentGold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'নতুন অর্ডার! Table ${first.tableNumber} • ${first.customerName} (৳${first.totalPrice.toStringAsFixed(0)})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: 'দেখুন',
              textColor: AppTheme.accentGold,
              onPressed: () {
                setState(() {
                  _selectedIndex = 4;
                  _latestNewOrder = null;
                });
              },
            ),
          ),
        );
      }
    });
  }

  void _onBillingChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _orderNotifSub?.cancel();
    _adminPushSub?.cancel();
    _billingService.removeListener(_onBillingChanged);
    _notificationChannelService.removeListener(_onAdminNotificationsChanged);
    super.dispose();
  }

  Future<void> _loadShopName() async {
    String name = await ShopSettingsService.getShopName();
    setState(() {
      _shopName = name;
    });
  }

  Future<void> _printPosReceipt(OrderModel order) async {
    final shopName = await ShopSettingsService.getShopName();
    final doc = await PdfFontHelper.buildPosReceiptPdf(order, shopName);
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
                  .where((o) => o.tableNumber == table.tableNumber && o.status != 'completed' && o.status != 'delivered' && o.status != 'cancelled')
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

  void _showNotificationsDialog({int? initialTab}) {
    final initialUnread = _notificationChannelService.unreadCount;
    final startTab = initialTab ?? (initialUnread > 0 ? 1 : 0);

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final adminNotifs = _notificationChannelService.notifications;
          final unreadAdminCount = _notificationChannelService.unreadCount;
          return DefaultTabController(
          length: 2,
          initialIndex: startTab,
          child: AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.notifications_active, color: AppTheme.primaryBrown),
                    SizedBox(width: 8),
                    Text('Notifications', style: TextStyle(fontSize: 18)),
                  ],
                ),
                IconButton(
                  tooltip: _soundEnabled ? 'Mute Sound' : 'Enable Sound',
                  icon: Icon(
                    _soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    color: _soundEnabled ? AppTheme.primaryBrown : Colors.grey,
                  ),
                  onPressed: () {
                    setState(() => _soundEnabled = !_soundEnabled);
                    setDialogState(() {});
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: 450,
              height: 390,
              child: Column(
                children: [
                  TabBar(
                    labelColor: AppTheme.primaryBrown,
                    unselectedLabelColor: AppTheme.lightBrown,
                    indicatorColor: AppTheme.primaryBrown,
                    tabs: [
                      Tab(text: 'অর্ডার ($_activeNotificationCount)'),
                      Tab(
                        text: unreadAdminCount > 0
                            ? 'নোটিফিকেশন চ্যানেল ($unreadAdminCount)'
                            : 'নোটিফিকেশন চ্যানেল',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TabBarView(
                      children: [
                        StreamBuilder<List<OrderModel>>(
                          stream: _orderService.getOrders(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(child: CircularProgressIndicator());
                            }
                            final orders = snapshot.data ?? [];
                            final pendingOrders = orders
                                .where((o) =>
                                    o.status != 'completed' &&
                                    o.status != 'delivered' &&
                                    o.status != 'cancelled')
                                .toList();

                            if (pendingOrders.isEmpty) {
                              return const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.notifications_none,
                                        size: 44, color: AppTheme.lightBrown),
                                    SizedBox(height: 8),
                                    Text(
                                      'কোনো নতুন অর্ডার নোটিফিকেশন নেই।',
                                      style: TextStyle(color: AppTheme.lightBrown),
                                    ),
                                  ],
                                ),
                              );
                            }

                            return ListView.separated(
                              itemCount: pendingOrders.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final o = pendingOrders[index];
                                final timeStr = o.createdAt
                                    .toLocal()
                                    .toString()
                                    .split(' ')[1]
                                    .substring(0, 5);
                                final isPending = o.status == 'pending';

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 4),
                                  leading: CircleAvatar(
                                    backgroundColor: isPending
                                        ? Colors.orange.withOpacity(0.18)
                                        : AppTheme.accentGold.withOpacity(0.3),
                                    child: Icon(
                                      isPending
                                          ? Icons.notifications_active
                                          : Icons.restaurant,
                                      color: isPending
                                          ? Colors.orange.shade800
                                          : AppTheme.primaryBrown,
                                      size: 19,
                                    ),
                                  ),
                                  title: Text(
                                    'Table ${o.tableNumber} • ${o.customerName}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    '${o.items.length} items • ৳${o.totalPrice.toStringAsFixed(0)} • ${o.status.toUpperCase()} ($timeStr)',
                                    style: const TextStyle(
                                        fontSize: 12, color: AppTheme.lightBrown),
                                  ),
                                  trailing: isPending
                                      ? ElevatedButton(
                                          onPressed: () =>
                                              _orderService.updateOrderStatus(o.id, 'cooking'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.orange.shade700,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            minimumSize: const Size(0, 30),
                                          ),
                                          child: const Text('Cook',
                                              style: TextStyle(fontSize: 11.5)),
                                        )
                                      : const Icon(Icons.arrow_forward_ios,
                                          size: 14, color: AppTheme.lightBrown),
                                  onTap: () {
                                    Navigator.pop(dialogContext);
                                    setState(() {
                                      _selectedIndex = 4;
                                      _latestNewOrder = null;
                                    });
                                  },
                                );
                              },
                            );
                          },
                        ),
                        if (adminNotifs.isEmpty)
                          const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.campaign_outlined,
                                    size: 44, color: AppTheme.lightBrown),
                                SizedBox(height: 8),
                                Text(
                                  'নোটিফিকেশন চ্যানেলে এখনো কোনো বার্তা নেই।',
                                  style: TextStyle(color: AppTheme.lightBrown),
                                ),
                              ],
                            ),
                          )
                        else
                          ListView.separated(
                            itemCount: adminNotifs.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final notif = adminNotifs[index];
                              final isUnread = _notificationChannelService
                                  .unreadNotifications
                                  .any((u) => u.deliveryToken == notif.deliveryToken);
                              final dt = notif.pushedAt ?? notif.createdAt;
                              final dtStr = dt != null
                                  ? DateFormat('dd MMM, hh:mm a').format(dt.toLocal())
                                  : '';

                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          notif.promoCode != null
                                              ? Icons.local_offer_rounded
                                              : Icons.campaign_rounded,
                                          size: 18,
                                          color: notif.promoCode != null
                                              ? Colors.orange.shade800
                                              : AppTheme.primaryBrown,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            notif.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                        if (isUnread)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppTheme.errorRed,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Text(
                                              'নতুন',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      notif.message,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textDark,
                                      ),
                                    ),
                                    if (dtStr.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        dtStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.lightBrown,
                                        ),
                                      ),
                                    ],
                                    if (notif.promoCode != null) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          ActionChip(
                                            visualDensity: VisualDensity.compact,
                                            avatar: const Icon(Icons.copy, size: 14),
                                            label: Text(
                                              notif.promoCode!,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            onPressed: () {
                                              Clipboard.setData(ClipboardData(
                                                  text: notif.promoCode!));
                                              ScaffoldMessenger.of(this.context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'কোড কপি হয়েছে: ${notif.promoCode}',
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                          ElevatedButton(
                                            onPressed: () {
                                              _notificationChannelService
                                                  .markAsRead(notif);
                                              Navigator.pop(dialogContext);
                                              _openSubscriptionWithPromo(
                                                  notif.promoCode!);
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppTheme.primaryBrown,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 10, vertical: 6),
                                              minimumSize: const Size(0, 30),
                                            ),
                                            child: const Text(
                                              'প্রোমো ব্যবহার করুন',
                                              style: TextStyle(fontSize: 11.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ] else if (isUnread) ...[
                                      const SizedBox(height: 4),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () async {
                                            await _notificationChannelService
                                                .markAsRead(notif);
                                            setDialogState(() {});
                                          },
                                          child: const Text('পড়া হয়েছে',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (unreadAdminCount > 0)
                TextButton(
                  onPressed: () async {
                    await _notificationChannelService.markAllAsRead();
                    setDialogState(() {});
                  },
                  child: const Text('সব পড়া হয়েছে'),
                ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  setState(() {
                    _selectedIndex = 4;
                    _latestNewOrder = null;
                  });
                },
                child: const Text('All Live Orders'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        },
      ),
    );
  }

  void _showProfileMenu() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Admin Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 32,
              backgroundColor: AppTheme.primaryBrown,
              child: Text('A', style: TextStyle(color: AppTheme.accentGold, fontSize: 24, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            const Text('Administrator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text(_shopName, style: const TextStyle(color: AppTheme.lightBrown)),
            const Divider(height: 24),
            ListTile(
              leading: const Icon(Icons.store, color: AppTheme.primaryBrown),
              title: const Text('Shop Profile & Settings'),
              onTap: () {
                Navigator.pop(context);
                setState(() {
                  _selectedIndex = 11; // Shop Profile
                });
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: AppTheme.errorRed),
              title: const Text('Logout', style: TextStyle(color: AppTheme.errorRed)),
              onTap: () async {
                Navigator.pop(context);
                await _authService.signOut();
                if (context.mounted) {
                  context.go('/login');
                }
              },
            ),
          ],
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
      body: SafeArea(
        child: Stack(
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
                          Builder(builder: (context) {
                            final totalNotifCount = _activeNotificationCount +
                                _notificationChannelService.unreadCount;
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: totalNotifCount > 0
                                        ? Colors.orange.withOpacity(0.12)
                                        : AppTheme.backgroundCream,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: IconButton(
                                    icon: Icon(
                                      totalNotifCount > 0
                                          ? Icons.notifications_active
                                          : Icons.notifications_outlined,
                                      color: totalNotifCount > 0
                                          ? Colors.orange.shade800
                                          : AppTheme.primaryBrown,
                                    ),
                                    onPressed: _showNotificationsDialog,
                                    tooltip: 'Notifications',
                                  ),
                                ),
                                if (totalNotifCount > 0)
                                  Positioned(
                                    right: -3,
                                    top: -3,
                                    child: IgnorePointer(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.errorRed,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        constraints: const BoxConstraints(minWidth: 18),
                                        child: Text(
                                          '$totalNotifCount',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          }),
                          const SizedBox(width: 16),
                          InkWell(
                            onTap: _showProfileMenu,
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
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
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppTheme.accentGold,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.asset(
                                    'assets/caffelogo.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Icon(Icons.coffee, color: AppTheme.primaryBrown, size: 28),
                                  ),
                                ),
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
                          _buildNavItem(12, Icons.history_rounded, 'Order History'),
                          _buildNavItem(5, Icons.kitchen_rounded, 'Kitchen Display'),
                          _buildNavItem(6, Icons.inventory_2_rounded, 'Inventory'),
                          _buildNavItem(7, Icons.people_alt_rounded, 'Staff Management'),
                          _buildNavItem(8, Icons.receipt_long_rounded, 'Expenses'),
                          _buildNavItem(9, Icons.bar_chart_rounded, 'Reports'),
                          _buildNavItem(10, Icons.card_giftcard_rounded, 'Loyalty & Customers'),
                          _buildNavItem(13, Icons.local_offer_rounded, 'Promo Codes & Discounts'),
                          _buildNavItem(11, Icons.store_rounded, 'Shop Profile'),
                          _buildNavItem(14, Icons.support_agent_rounded, 'Support & Help'),
                          const SizedBox(height: 8),
                          ListTile(
                            leading: const Icon(Icons.workspace_premium_rounded, color: AppTheme.accentGold),
                            title: const Text('Pro Plan & Upgrade', style: TextStyle(color: AppTheme.accentGold, fontWeight: FontWeight.bold)),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const SubscriptionScreen()),
                              );
                            },
                          ),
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
      case 12:
        return const OrderHistoryScreen();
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
      case 13:
        return const PromoCodesScreen();
      case 14:
        return const UserSupportScreen();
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
                return StreamBuilder<List<CustomerModel>>(
                  stream: _customerService.getCustomers(),
                  builder: (context, customerSnapshot) {
                    final orders = orderSnapshot.data ?? [];
                    final tables = tableSnapshot.data ?? [];
                    final expenses = expenseSnapshot.data ?? [];
                    final customers = customerSnapshot.data ?? [];

                    final now = DateTime.now();
                    double totalSales = 0.0;
                    double todaySales = 0.0;
                    int todayOrdersCount = 0;
                    int activeOrdersCount = 0;

                    for (var o in orders) {
                      final created = o.createdAt.toLocal();
                      final isToday = created.year == now.year &&
                          created.month == now.month &&
                          created.day == now.day;
                      if (o.status == 'completed' || o.status == 'delivered') {
                        totalSales += o.totalPrice;
                        if (isToday) {
                          todaySales += o.totalPrice;
                          todayOrdersCount++;
                        }
                      }
                      if (o.status == 'pending' || o.status == 'cooking' || o.status == 'ready') {
                        activeOrdersCount++;
                      }
                    }

                    final int occupiedTablesCount =
                        tables.where((t) => t.status == 'occupied').length;
                    final int availableTablesCount = tables.length - occupiedTablesCount;
                    final double totalExpenses =
                        expenses.fold(0.0, (sum, e) => sum + e.amount);
                    final double netProfit = totalSales - totalExpenses;

                    final royalCustomers = customers.where((c) => c.isRoyal).toList();
                    final regularCount = customers.length - royalCustomers.length;

                    final activeOrdersList = orders
                        .where((o) =>
                            o.status != 'completed' &&
                            o.status != 'delivered' &&
                            o.status != 'cancelled')
                        .toList();

                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_latestNewOrder != null) _buildNewOrderAlertBanner(),
                          if (_notificationChannelService.latestUnreadBannerNotification != null)
                            _buildAdminNotificationBanner(
                              _notificationChannelService.latestUnreadBannerNotification!,
                            ),
                          if (_billingService.canUseNewUserWelcomePromo)
                            _buildNewUserWelcomePromoBanner(),
                          if (_billingService.isExpiringSoon) _buildExpiringSoonBanner(),

                          // 1. Espresso Hero Summary Card
                          _buildHeroSummaryCard(
                            todaySales: todaySales,
                            todayOrdersCount: todayOrdersCount,
                            totalSales: totalSales,
                            netProfit: netProfit,
                            activeOrdersCount: activeOrdersCount,
                          ),
                          const SizedBox(height: 20),

                          // 2. 4 Clean KPI Cards
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth;
                              final cols = w > 1000 ? 4 : (w > 520 ? 2 : 1);
                              final cardW = (w - (cols - 1) * 14) / cols;

                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: [
                                  SizedBox(
                                    width: cardW > 180 ? cardW : w,
                                    child: _buildStatCard(
                                      'Active Orders',
                                      '$activeOrdersCount',
                                      Icons.local_fire_department_rounded,
                                      Colors.deepOrange,
                                      const Color(0xFFFFF3E0),
                                      () => setState(() => _selectedIndex = 4),
                                      subtitle: 'Tap to open Live Orders',
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardW > 180 ? cardW : w,
                                    child: _buildStatCard(
                                      'Floor Tables',
                                      '$occupiedTablesCount / ${tables.length}',
                                      Icons.table_restaurant_rounded,
                                      Colors.blue.shade700,
                                      const Color(0xFFE3F2FD),
                                      () => _showTableOrdersControlDialog(tables, orders),
                                      subtitle: '$availableTablesCount available right now',
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardW > 180 ? cardW : w,
                                    child: _buildStatCard(
                                      'Customers',
                                      '${customers.length}',
                                      Icons.workspace_premium_rounded,
                                      AppTheme.primaryBrown,
                                      AppTheme.accentGold.withOpacity(0.22),
                                      () => setState(() => _selectedIndex = 10),
                                      subtitle:
                                          '${royalCustomers.length} Royal • $regularCount Regular',
                                    ),
                                  ),
                                  SizedBox(
                                    width: cardW > 180 ? cardW : w,
                                    child: _buildStatCard(
                                      'Total Expenses',
                                      '৳${totalExpenses.toStringAsFixed(0)}',
                                      Icons.account_balance_wallet_rounded,
                                      Colors.red.shade700,
                                      const Color(0xFFFFEBEE),
                                      () => setState(() => _selectedIndex = 8),
                                      subtitle:
                                          'Net: ৳${netProfit.toStringAsFixed(0)}',
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),

                          // 3. Responsive 2-Column Workspace (Orders left, Floor & Royal right)
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 900;
                              final ordersSection = _buildLiveOrdersSection(activeOrdersList);
                              final sideColumn = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildFloorTablesPanel(tables, orders),
                                  const SizedBox(height: 20),
                                  _buildQuickToolsGrid(),
                                  const SizedBox(height: 20),
                                  _buildRoyalSpotlightPanel(royalCustomers),
                                ],
                              );

                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 3, child: ordersSection),
                                    const SizedBox(width: 20),
                                    Expanded(flex: 2, child: sideColumn),
                                  ],
                                );
                              }

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ordersSection,
                                  const SizedBox(height: 24),
                                  sideColumn,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildNewOrderAlertBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryBrown,
            AppTheme.primaryBrown.withOpacity(0.88),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrown.withOpacity(0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active, color: AppTheme.accentGold, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'নতুন অর্ডার এসেছে!',
                  style: TextStyle(
                    color: AppTheme.accentGold,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Table ${_latestNewOrder!.tableNumber} • ${_latestNewOrder!.customerName} — ৳${_latestNewOrder!.totalPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedIndex = 4;
                _latestNewOrder = null;
              });
            },
            style: TextButton.styleFrom(
              backgroundColor: AppTheme.accentGold,
              foregroundColor: AppTheme.textDark,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: const Text(
              'অর্ডার দেখুন',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white70, size: 18),
            onPressed: () => setState(() => _latestNewOrder = null),
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }

  Widget _buildAdminNotificationBanner(AdminNotificationModel notif) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.accentGold.withOpacity(0.24),
            Colors.amber.shade50,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.accentGold),
      ),
      child: Row(
        children: [
          Icon(
            notif.promoCode != null
                ? Icons.local_offer_rounded
                : Icons.campaign_rounded,
            color: AppTheme.primaryBrown,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notif.title,
                  style: const TextStyle(
                    color: AppTheme.primaryBrown,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notif.message,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (notif.promoCode != null)
            ElevatedButton(
              onPressed: () {
                _notificationChannelService.markAsRead(notif);
                _openSubscriptionWithPromo(notif.promoCode!);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBrown,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              child: Text('কোড: ${notif.promoCode}'),
            ),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: AppTheme.lightBrown),
            tooltip: 'Dismiss',
            onPressed: () => _notificationChannelService.markAsRead(notif),
          ),
        ],
      ),
    );
  }

  Widget _buildNewUserWelcomePromoBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.shade400, width: 1.4),
      ),
      child: Row(
        children: [
          Icon(Icons.workspace_premium, color: Colors.green.shade700, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'নতুন অ্যাকাউন্ট উপহার! ১ম মাস সব প্রো ফিচার ফ্রি!',
                  style: TextStyle(
                    color: Colors.green.shade900,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'প্রোমো কোড ${SubscriptionConfig.newUserPromoCode} ব্যবহার করে ৩০ দিনের জন্য সব প্রিমিয়াম সুবিধা চালু করুন।',
                  style: TextStyle(
                    color: Colors.green.shade800,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () =>
                _openSubscriptionWithPromo(SubscriptionConfig.newUserPromoCode),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('${SubscriptionConfig.newUserPromoCode} নিন'),
          ),
        ],
      ),
    );
  }

  Widget _buildExpiringSoonBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade400),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'আপনার প্রিমিয়াম সাবস্ক্রিপশনের মেয়াদ আর ${_billingService.daysRemaining} দিন বাকি! নিরবচ্ছিন্ন সেবা পেতে রিনিউ করুন।',
              style: TextStyle(
                color: Colors.orange.shade900,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
            ),
            child: const Text('রিনিউ করুন'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSummaryCard({
    required double todaySales,
    required int todayOrdersCount,
    required double totalSales,
    required double netProfit,
    required int activeOrdersCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3E2D25), Color(0xFF5D463B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBrown.withOpacity(0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 16,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.accentGold.withOpacity(0.5)),
                    ),
                    child: Text(
                      _shopName.toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.accentGold,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '•  $todayOrdersCount completed today',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Today\'s Revenue',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                '৳${todaySales.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'All-time Sales: ৳${totalSales.toStringAsFixed(0)}   |   Net Profit: ৳${netProfit.toStringAsFixed(0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 4),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentGold,
                  foregroundColor: AppTheme.textDark,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.receipt_long_rounded, size: 18),
                label: Text(
                  activeOrdersCount > 0 ? 'Live Orders ($activeOrdersCount)' : 'Live Orders',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 5),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withOpacity(0.35)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.soup_kitchen_rounded, size: 18),
                label: const Text('Kitchen'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveOrdersSection(List<OrderModel> activeOrdersList) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: Colors.orange, size: 22),
                  const SizedBox(width: 6),
                  const Text(
                    'Active Order Queue',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  if (activeOrdersList.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${activeOrdersList.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              TextButton(
                onPressed: () => setState(() => _selectedIndex = 4),
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          activeOrdersList.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.coffee_rounded,
                            size: 40, color: AppTheme.lightBrown.withOpacity(0.5)),
                        const SizedBox(height: 8),
                        const Text(
                          'No active orders right now ☕',
                          style: TextStyle(color: AppTheme.lightBrown),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activeOrdersList.take(5).length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _buildDashboardOrderCard(activeOrdersList[index]),
                ),
        ],
      ),
    );
  }

  Widget _buildFloorTablesPanel(List<TableModel> tables, List<OrderModel> orders) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.grid_view_rounded, color: AppTheme.primaryBrown, size: 19),
                  SizedBox(width: 7),
                  Text(
                    'Floor Tables',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => setState(() => _selectedIndex = 3),
                child: const Text('Manage'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          tables.isEmpty
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('কোনো টেবিল নেই', style: TextStyle(color: AppTheme.lightBrown)),
                    ElevatedButton(
                      onPressed: () => setState(() => _selectedIndex = 3),
                      child: const Text('Add Table'),
                    ),
                  ],
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tables.map((table) {
                    final isOccupied = table.status == 'occupied';
                    return InkWell(
                      onTap: () => _showTableOrdersControlDialog(tables, orders),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          color: isOccupied
                              ? Colors.orange.withOpacity(0.12)
                              : Colors.green.withOpacity(0.09),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isOccupied
                                ? Colors.orange.withOpacity(0.55)
                                : Colors.green.withOpacity(0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: isOccupied ? Colors.orange : Colors.green,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              table.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: AppTheme.textDark,
                              ),
                            ),
                            if (isOccupied &&
                                table.currentCustomerName != null &&
                                table.currentCustomerName!.isNotEmpty) ...[
                              const SizedBox(width: 4),
                              Text(
                                '• ${table.currentCustomerName}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ],
      ),
    );
  }

  Widget _buildQuickToolsGrid() {
    final tools = [
      (Icons.restaurant_menu_rounded, 'Menu', Colors.teal, 1),
      (Icons.category_rounded, 'Categories', Colors.brown, 2),
      (Icons.table_restaurant_rounded, 'Tables & QR', Colors.blue, 3),
      (Icons.workspace_premium_rounded, 'Customers', AppTheme.primaryBrown, 10),
      (Icons.inventory_2_rounded, 'Inventory', Colors.deepPurple, 6),
      (Icons.bar_chart_rounded, 'Reports', Colors.indigo, 9),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Shortcuts',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileW = (constraints.maxWidth - 16) / 3;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: tools.map((t) {
                  return InkWell(
                    onTap: () => setState(() => _selectedIndex = t.$4),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: tileW > 70 ? tileW : 90,
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                      decoration: BoxDecoration(
                        color: t.$3.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.$3.withOpacity(0.18)),
                      ),
                      child: Column(
                        children: [
                          Icon(t.$1, color: t.$3, size: 22),
                          const SizedBox(height: 6),
                          Text(
                            t.$2,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRoyalSpotlightPanel(List<CustomerModel> royalCustomers) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.accentGold.withOpacity(0.45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.workspace_premium, color: AppTheme.accentGold, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'Royal Members',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => setState(() => _selectedIndex = 10),
                child: const Text('All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (royalCustomers.isEmpty)
            const Text(
              'এখনো কোনো Royal Customer নেই।',
              style: TextStyle(fontSize: 12.5, color: AppTheme.lightBrown),
            )
          else
            ...royalCustomers.take(3).map((c) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => setState(() => _selectedIndex = 10),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundCream,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 15,
                          backgroundColor: AppTheme.primaryBrown,
                          child: Icon(Icons.workspace_premium,
                              color: AppTheme.accentGold, size: 16),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ),
                        Text(
                          '⭐ ${c.loyaltyPoints} pts',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryBrown,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDashboardOrderCard(OrderModel order) {
    String? nextStatus;
    String nextLabel = '';
    Color nextColor = AppTheme.primaryBrown;
    Color statusColor = Colors.orange;

    if (order.status == 'pending') {
      nextStatus = 'cooking';
      nextLabel = 'Cook';
      nextColor = Colors.orange.shade700;
      statusColor = Colors.orange.shade700;
    } else if (order.status == 'cooking') {
      nextStatus = 'ready';
      nextLabel = 'Ready';
      nextColor = Colors.blue.shade700;
      statusColor = Colors.blue.shade700;
    } else if (order.status == 'ready') {
      nextStatus = 'completed';
      nextLabel = 'Complete';
      nextColor = Colors.green.shade700;
      statusColor = Colors.green.shade700;
    }

    final itemSummary = order.items
        .take(2)
        .map((i) => '${i.quantity}x ${i.name}')
        .join(', ') +
        (order.items.length > 2 ? ' +${order.items.length - 2} more' : '');

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.backgroundCream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightBrown.withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppTheme.primaryBrown,
                child: Text(
                  'T${order.tableNumber}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentGold,
                    fontSize: 11.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            order.customerName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            order.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      itemSummary.isEmpty ? '${order.items.length} items' : itemSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '৳${order.totalPrice.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15.5,
                  color: AppTheme.primaryBrown,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Payment: ${order.paymentStatus.toUpperCase()}',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.lightBrown),
              ),
              Row(
                children: [
                  if (nextStatus != null) ...[
                    ElevatedButton.icon(
                      onPressed: () => _orderService.updateOrderStatus(order.id, nextStatus!),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: nextColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        minimumSize: const Size(0, 28),
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 13),
                      label: Text(nextLabel, style: const TextStyle(fontSize: 11.5)),
                    ),
                    const SizedBox(width: 6),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => _printPosReceipt(order),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryBrown,
                      side: BorderSide(color: AppTheme.primaryBrown.withOpacity(0.3)),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      minimumSize: const Size(0, 28),
                    ),
                    icon: const Icon(Icons.print, size: 13),
                    label: const Text('Print', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    Color bgColor,
    VoidCallback? onTap, {
    String? subtitle,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: onTap != null ? color.withOpacity(0.35) : Colors.grey.withOpacity(0.12),
            width: 1.2,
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
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.lightBrown,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.arrow_forward_ios_rounded, color: color.withOpacity(0.55), size: 13),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11.5, color: AppTheme.lightBrown),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
