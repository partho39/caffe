import 'dart:async';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../services/menu/menu_service.dart';
import '../../services/order/order_service.dart';

class CustomerOrderingScreen extends StatefulWidget {
  final String tableId;
  final String cardCode;

  const CustomerOrderingScreen({super.key, required this.tableId, this.cardCode = ''});

  @override
  State<CustomerOrderingScreen> createState() => _CustomerOrderingScreenState();
}

class _CustomerOrderingScreenState extends State<CustomerOrderingScreen> {
  final OrderService _orderService = OrderService();
  final Uuid _uuid = const Uuid();

  final TextEditingController _nameController = TextEditingController();
  bool _isNameEntered = false;
  bool _justSubmitted = false;
  OrderModel? _submittedOrder;
  
  bool _isLoadingTable = true;
  String? _tableError;
  int _tableNumber = 1;
  String _tableName = 'Table';
  String? _tableShopId;

  List<TableModel> _availableTables = [];
  TableModel? _selectedTable;

  int _customerLoyaltyPoints = 0;
  double _discountPercentage = 0.0;

  final ValueNotifier<Map<String, OrderItemModel>> _cartNotifier = ValueNotifier({});

  @override
  void initState() {
    super.initState();
    _fetchTableDetails();
    if (widget.cardCode.isNotEmpty) {
      _verifyCardCode(widget.cardCode);
    }
  }

  Future<void> _verifyCardCode(String code) async {
    try {
      final query = await FirebaseFirestore.instance
          .collection('customers')
          .where('cardCode', isEqualTo: code)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        String customerName = data['name'] ?? '';
        int points = data['loyaltyPoints'] ?? 0;

        double discount = 0.0;
        if (points >= 200) {
          discount = 0.20; // 20% off
        } else if (points >= 100) {
          discount = 0.10; // 10% off
        }

        setState(() {
          _nameController.text = customerName;
          _customerLoyaltyPoints = points;
          _discountPercentage = discount;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Card Scanned! Welcome back, $customerName ($points Pts, ${(discount * 100).toInt()}% OFF unlocked)'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchTableDetails() async {
    if (widget.tableId.isEmpty) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('tables')
            .where('status', isEqualTo: 'available')
            .get();
        final tables = snapshot.docs.map((doc) => TableModel.fromMap(doc.data())).toList();
        setState(() {
          _availableTables = tables;
          if (tables.isNotEmpty) {
            _selectedTable = tables.first;
            _tableNumber = _selectedTable!.tableNumber;
            _tableName = _selectedTable!.name;
            _tableShopId = _selectedTable!.shopId;
          }
          _isLoadingTable = false;
        });
      } catch (e) {
        setState(() {
          _isLoadingTable = false;
          _tableError = 'Error loading tables: $e';
        });
      }
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance.collection('tables').doc(widget.tableId).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _tableNumber = data['tableNumber'] ?? 1;
          _tableName = data['name'] ?? 'Table $_tableNumber';
          _tableShopId = data['shopId'] ?? 'default_shop';
          _isLoadingTable = false;
        });
      } else {
        setState(() {
          _isLoadingTable = false;
          _tableError = 'Table not found or has been removed.';
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingTable = false;
        _tableError = 'Error loading table: $e';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cartNotifier.dispose();
    super.dispose();
  }

  void _addToCart(MenuItemModel item) {
    final currentCart = Map<String, OrderItemModel>.from(_cartNotifier.value);
    if (currentCart.containsKey(item.id)) {
      final existing = currentCart[item.id]!;
      currentCart[item.id] = OrderItemModel(
        menuItemId: item.id,
        name: item.name,
        price: item.price,
        quantity: existing.quantity + 1,
      );
    } else {
      currentCart[item.id] = OrderItemModel(
        menuItemId: item.id,
        name: item.name,
        price: item.price,
        quantity: 1,
      );
    }
    _cartNotifier.value = currentCart;
  }

  void _removeFromCart(String itemId) {
    final currentCart = Map<String, OrderItemModel>.from(_cartNotifier.value);
    if (currentCart.containsKey(itemId)) {
      if (currentCart[itemId]!.quantity > 1) {
        final existing = currentCart[itemId]!;
        currentCart[itemId] = OrderItemModel(
          menuItemId: existing.menuItemId,
          name: existing.name,
          price: existing.price,
          quantity: existing.quantity - 1,
        );
      } else {
        currentCart.remove(itemId);
      }
    }
    _cartNotifier.value = currentCart;
  }

  double get _subtotalPrice {
    double total = 0.0;
    _cartNotifier.value.forEach((key, item) {
      total += item.price * item.quantity;
    });
    return total;
  }

  double get _discountAmount {
    return _subtotalPrice * _discountPercentage;
  }

  double get _totalPrice {
    return _subtotalPrice - _discountAmount;
  }

  int get _totalItemsCount {
    int count = 0;
    _cartNotifier.value.forEach((key, item) {
      count += item.quantity;
    });
    return count;
  }

  Future<void> _verifyCustomerAndStart() async {
    String input = _nameController.text.trim();
    if (input.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name or loyalty card code!')),
      );
      return;
    }

    try {
      final queryByName = await FirebaseFirestore.instance
          .collection('customers')
          .where('name', isEqualTo: input)
          .get();
      
      final queryByCode = await FirebaseFirestore.instance
          .collection('customers')
          .where('cardCode', isEqualTo: input)
          .get();

      var docs = [...queryByName.docs, ...queryByCode.docs];
      int points = 0;
      String customerName = input;

      if (docs.isNotEmpty) {
        final data = docs.first.data();
        points = data['loyaltyPoints'] ?? 0;
        customerName = data['name'] ?? input;
      }

      double discount = 0.0;
      if (points >= 200) {
        discount = 0.20; // 20% off
      } else if (points >= 100) {
        discount = 0.10; // 10% off
      }

      setState(() {
        _nameController.text = customerName;
        _customerLoyaltyPoints = points;
        _discountPercentage = discount;
        _isNameEntered = true;
      });

      if (discount > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loyalty Applied! You have $points points (${(discount * 100).toInt()}% OFF discount unlocked!)'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isNameEntered = true;
      });
    }
  }

  Future<void> _checkout() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name to order!')),
      );
      return;
    }
    if (_cartNotifier.value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your cart is empty!')),
      );
      return;
    }
    if (_cartNotifier.value.length > 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 20 distinct items allowed per order!')),
      );
      return;
    }

    OrderModel order = OrderModel(
      id: _uuid.v4(),
      shopId: _tableShopId ?? 'default_shop',
      tableNumber: _tableNumber,
      customerName: _nameController.text.trim(),
      items: _cartNotifier.value.values.toList(),
      totalPrice: _totalPrice,
      status: 'pending',
      paymentStatus: 'cash_due',
      createdAt: DateTime.now(),
    );

    try {
      await _orderService.createOrder(order, tableId: widget.tableId);
      setState(() {
        _cartNotifier.value = {};
        _justSubmitted = true;
        _submittedOrder = order;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order placed successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error placing order: $e')),
        );
      }
    }
  }

  Future<void> _downloadReceipt(OrderModel order) async {
    final doc = pw.Document();
    final shopName = _tableName;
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
                  child: pw.Text('CUSTOMER ORDER RECEIPT',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('Table: $_tableName',
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text('Customer: ${order.customerName}',
                    style: pw.TextStyle(fontSize: 12)),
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
                pw.Text('Status: ${order.status.toUpperCase()}',
                    style: const pw.TextStyle(fontSize: 10)),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Center(
                  child: pw.Text('Thank you for ordering!',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
              ],
            ),
          );
        },
      ),
    );

    final safeReceiptId = order.id.length >= 6 ? order.id.substring(0, 6) : order.id.padRight(6, '0');
    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: 'Receipt_$safeReceiptId.pdf');
  }

  void _showCartBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => ValueListenableBuilder<Map<String, OrderItemModel>>(
          valueListenable: _cartNotifier,
          builder: (context, cart, child) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.78,
              decoration: const BoxDecoration(
                color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryBrown,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Current Order / Cart',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: cart.isEmpty
                        ? const Center(
                            child: Text(
                              'Your cart is empty',
                              style: TextStyle(color: AppTheme.lightBrown),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: cart.values.length,
                            itemBuilder: (context, index) {
                              final cartItem = cart.values.toList()[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            cartItem.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            'Tk ${cartItem.price.toStringAsFixed(0)} x ${cartItem.quantity}',
                                            style: const TextStyle(
                                              color: AppTheme.lightBrown,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline, size: 20),
                                          onPressed: () => _removeFromCart(cartItem.menuItemId),
                                        ),
                                        Text('${cartItem.quantity}',
                                            style: const TextStyle(fontWeight: FontWeight.bold)),
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline, size: 20),
                                          onPressed: () {
                                            _addToCart(MenuItemModel(
                                              id: cartItem.menuItemId,
                                              categoryId: '',
                                              name: cartItem.name,
                                              description: '',
                                              price: cartItem.price,
                                              imageUrl: '',
                                              isAvailable: true,
                                            ));
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: Color(0xFFE0E0E0), width: 1),
                      ),
                    ),
                    child: Column(
                      children: [
                        if (_discountPercentage > 0) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Subtotal: Tk ${_subtotalPrice.toStringAsFixed(0)}', style: const TextStyle(color: AppTheme.lightBrown)),
                              Text('Discount (${(_discountPercentage * 100).toInt()}%): -Tk ${_discountAmount.toStringAsFixed(0)}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total:',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Tk ${_totalPrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryBrown,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _checkout();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text(
                              'Place Order (Cash Payment)',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingTable) {
      return Scaffold(
        appBar: AppBar(title: const Text('QR Ordering & Loyalty Card')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_tableError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('QR Ordering & Loyalty Card')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  _tableError!,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('Go to Admin Login'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('$_tableName • Direct Ordering'),
        actions: [
          ValueListenableBuilder<Map<String, OrderItemModel>>(
            valueListenable: _cartNotifier,
            builder: (context, cart, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.shopping_cart),
                    onPressed: _showCartBottomSheet,
                    tooltip: 'View Cart',
                  ),
                  if (cart.isNotEmpty)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppTheme.accentGold,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$_totalItemsCount',
                          style: const TextStyle(
                            color: AppTheme.primaryBrown,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('tableNumber', isEqualTo: _tableNumber)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox.expand(
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final docs = snapshot.data?.docs ?? [];
          OrderModel? activeOrder;
          for (var doc in docs) {
            final order = OrderModel.fromMap(doc.data() as Map<String, dynamic>);
            if (order.status != 'completed') {
              activeOrder = order;
              break;
            }
          }

          if (_justSubmitted && _submittedOrder != null) {
            return SizedBox.expand(child: _buildOrderConfirmationPage(_submittedOrder!));
          }

          if (activeOrder != null) {
            return SizedBox.expand(child: _buildActiveOrderStatusView(activeOrder));
          }

          if (!_isNameEntered) {
            return SizedBox.expand(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const FaIcon(FontAwesomeIcons.mugHot, size: 64, color: AppTheme.primaryBrown),
                        const SizedBox(height: 16),
                        Text(
                          widget.cardCode.isNotEmpty ? 'Card Scanned Successfully!' : (widget.tableId.isEmpty ? 'VIP Loyalty Card Ordering' : 'Welcome to $_tableName'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryBrown,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.cardCode.isNotEmpty ? 'Welcome back! Your name was automatically loaded from your loyalty card.' : 'Enter your Name or Loyalty Card Code (e.g. LC-000001) to order & redeem rewards',
                          style: const TextStyle(color: AppTheme.lightBrown),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        if (_availableTables.isNotEmpty && widget.tableId.isEmpty) ...[
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Select Available Table:', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryBrown)),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<TableModel>(
                            value: _selectedTable,
                            decoration: const InputDecoration(
                              labelText: 'Table',
                              prefixIcon: Icon(Icons.table_restaurant, color: AppTheme.lightBrown),
                            ),
                            items: _availableTables.map((t) {
                              return DropdownMenuItem(
                                value: t,
                                child: Text(t.name),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedTable = val;
                                  _tableNumber = val.tableNumber;
                                  _tableName = val.name;
                                  _tableShopId = val.shopId;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 20),
                        ],
                        TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Your Name (Auto-filled from Card)',
                            prefixIcon: Icon(Icons.person, color: AppTheme.lightBrown),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _verifyCustomerAndStart,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryBrown,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Start Ordering with Rewards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          // Menu & Cart Ordering View
          return LayoutBuilder(
            builder: (context, constraints) {
              bool isDesktop = constraints.maxWidth >= 800;

              Widget menuWidget = CustomerMenuSection(
                shopId: _tableShopId,
                onAddToCart: _addToCart,
              );

              return SizedBox.expand(
                child: isDesktop
                    ? Row(
                        children: [
                          Expanded(flex: 2, child: menuWidget),
                          Container(
                            width: 380,
                            decoration: const BoxDecoration(
                              color: AppTheme.surfaceWhite,
                              border: Border(
                                left: BorderSide(color: Color(0xFFE0E0E0), width: 1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  color: AppTheme.primaryBrown,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Current Order / Cart',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (_customerLoyaltyPoints > 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.accentGold,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '⭐ $_customerLoyaltyPoints Pts',
                                            style: const TextStyle(color: AppTheme.primaryBrown, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: ValueListenableBuilder<Map<String, OrderItemModel>>(
                                    valueListenable: _cartNotifier,
                                    builder: (context, cart, child) {
                                      return cart.isEmpty
                                          ? const Center(
                                              child: Text(
                                                'Your cart is empty',
                                                style: TextStyle(color: AppTheme.lightBrown),
                                              ),
                                            )
                                          : ListView.builder(
                                              padding: const EdgeInsets.all(16),
                                              itemCount: cart.values.length,
                                              itemBuilder: (context, index) {
                                                final cartItem = cart.values.toList()[index];
                                                return Padding(
                                                  padding: const EdgeInsets.only(bottom: 12),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Text(
                                                              cartItem.name,
                                                              style: const TextStyle(
                                                                fontWeight: FontWeight.bold,
                                                              ),
                                                            ),
                                                            Text(
                                                              'Tk ${cartItem.price.toStringAsFixed(0)} x ${cartItem.quantity}',
                                                              style: const TextStyle(
                                                                color: AppTheme.lightBrown,
                                                                fontSize: 13,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      Row(
                                                        children: [
                                                          IconButton(
                                                            icon: const Icon(Icons.remove_circle_outline, size: 20),
                                                            onPressed: () => _removeFromCart(cartItem.menuItemId),
                                                          ),
                                                          Text('${cartItem.quantity}',
                                                              style: const TextStyle(fontWeight: FontWeight.bold)),
                                                          IconButton(
                                                            icon: const Icon(Icons.add_circle_outline, size: 20),
                                                            onPressed: () {
                                                              _addToCart(MenuItemModel(
                                                                id: cartItem.menuItemId,
                                                                categoryId: '',
                                                                name: cartItem.name,
                                                                description: '',
                                                                price: cartItem.price,
                                                                imageUrl: '',
                                                                isAvailable: true,
                                                              ));
                                                            },
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            );
                                    },
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: Color(0xFFE0E0E0), width: 1),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      if (_discountPercentage > 0) ...[
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('Subtotal: Tk ${_subtotalPrice.toStringAsFixed(0)}', style: const TextStyle(color: AppTheme.lightBrown)),
                                            Text('Discount (${(_discountPercentage * 100).toInt()}%): -Tk ${_discountAmount.toStringAsFixed(0)}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                      ],
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'Total:',
                                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                          ),
                                          ValueListenableBuilder<Map<String, OrderItemModel>>(
                                            valueListenable: _cartNotifier,
                                            builder: (context, cart, child) {
                                              return Text(
                                                'Tk ${_totalPrice.toStringAsFixed(0)}',
                                                style: const TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.primaryBrown,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: _checkout,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                            padding: const EdgeInsets.symmetric(vertical: 14),
                                          ),
                                          child: const Text(
                                            'Place Order (Cash Payment)',
                                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        children: [
                          Positioned.fill(child: menuWidget),
                          ValueListenableBuilder<Map<String, OrderItemModel>>(
                            valueListenable: _cartNotifier,
                            builder: (context, cart, child) {
                              if (cart.isEmpty) return const SizedBox.shrink();
                              return Positioned(
                                bottom: 16,
                                left: 16,
                                right: 16,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBrown,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.shopping_cart, color: AppTheme.accentGold),
                                          const SizedBox(width: 8),
                                          Text(
                                            '$_totalItemsCount items • Tk ${_totalPrice.toStringAsFixed(0)}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                      ElevatedButton(
                                        onPressed: _showCartBottomSheet,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.accentGold,
                                          foregroundColor: AppTheme.primaryBrown,
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        ),
                                        child: const Text('View Cart', style: TextStyle(fontWeight: FontWeight.bold)),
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
      ),
    );
  }

  Widget _buildOrderConfirmationPage(OrderModel order) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.check_circle, size: 64, color: Colors.green),
              const SizedBox(height: 16),
              const Text(
                'Order Confirmed!',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryBrown,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text(
                'Thank you for your order.',
                style: TextStyle(fontSize: 16, color: AppTheme.lightBrown),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundCream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Order ID:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          (order.id.length >= 8 ? order.id.substring(0, 8) : order.id.padRight(8, '0')).toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Table:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(_tableName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Customer Name:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(order.customerName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text('Ordered Items:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...order.items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('• ${item.name} x ${item.quantity}'),
                              Text('Tk ${(item.price * item.quantity).toStringAsFixed(0)}'),
                            ],
                          ),
                        )),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Amount:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          'Tk ${order.totalPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: AppTheme.primaryBrown,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Current Status:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'PENDING',
                            style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Your order has been successfully received. Thank you for choosing us!',
                style: TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _downloadReceipt(order),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGold,
                    foregroundColor: AppTheme.primaryBrown,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.download),
                  label: const Text(
                    'Download Receipt (PDF)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _justSubmitted = false;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBrown,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'View Order Status',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveOrderStatusView(OrderModel order) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.hourglass_top, size: 48, color: AppTheme.accentGold),
              const SizedBox(height: 16),
              Text(
                '$_tableName - Active Order',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryBrown,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Customer: ${order.customerName}',
                style: const TextStyle(fontSize: 16, color: AppTheme.lightBrown),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundCream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Live Order Progress',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryBrown),
                    ),
                    const SizedBox(height: 12),
                    _buildStatusSteps(order.status),
                    const Divider(height: 24),
                    const Text('Ordered Items:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...order.items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('• ${item.name} x ${item.quantity}'),
                              Text('Tk ${(item.price * item.quantity).toStringAsFixed(0)}'),
                            ],
                          ),
                        )),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Price:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(
                          'Tk ${order.totalPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: AppTheme.primaryBrown,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _downloadReceipt(order),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGold,
                    foregroundColor: AppTheme.primaryBrown,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.download, size: 18),
                  label: const Text(
                    'Download Receipt (PDF)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your order is active. New orders cannot be placed until this order is completed by the restaurant.',
                style: TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _getStatusStepIndex(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 0;
      case 'cooking':
        return 1;
      case 'ready':
        return 2;
      case 'delivered':
        return 3;
      case 'completed':
        return 4;
      default:
        return 0;
    }
  }

  Widget _buildStatusSteps(String currentStatus) {
    int currentIndex = _getStatusStepIndex(currentStatus);
    List<String> steps = ['Pending', 'Cooking', 'Ready', 'Delivered', 'Complete'];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(steps.length, (index) {
        bool isDone = index <= currentIndex;
        return Column(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? AppTheme.primaryBrown : Colors.grey.withOpacity(0.3),
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: isDone ? Colors.white : Colors.grey[700],
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              steps[index],
              style: TextStyle(
                fontSize: 10,
                fontWeight: isDone ? FontWeight.bold : FontWeight.normal,
                color: isDone ? AppTheme.primaryBrown : Colors.grey,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class CustomerMenuSection extends StatefulWidget {
  final String? shopId;
  final Function(MenuItemModel) onAddToCart;

  const CustomerMenuSection({super.key, required this.shopId, required this.onAddToCart});

  @override
  State<CustomerMenuSection> createState() => _CustomerMenuSectionState();
}

class _CustomerMenuSectionState extends State<CustomerMenuSection> {
  final MenuService _menuService = MenuService();
  String _selectedCategory = 'all';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CategoryModel>>(
      stream: _menuService.getCategories(shopId: widget.shopId),
      builder: (context, catSnapshot) {
        final categories = catSnapshot.data ?? [];

        return StreamBuilder<List<MenuItemModel>>(
          stream: _menuService.getMenuItems(shopId: widget.shopId),
          builder: (context, menuSnapshot) {
            if (menuSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final allItems = menuSnapshot.data ?? [];
            final availableItems = allItems.where((item) {
              if (!item.isAvailable) return false;
              if (_selectedCategory == 'all') return true;
              return item.categoryId == _selectedCategory;
            }).toList();

            return Column(
              children: [
                Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _buildCategoryChip('All', 'all'),
                      ...categories.map((cat) => _buildCategoryChip(cat.name, cat.id)),
                    ],
                  ),
                ),
                Expanded(
                  child: availableItems.isEmpty
                      ? const Center(child: Text('No menu items available in this category.'))
                      : GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 200,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                            childAspectRatio: 0.75,
                          ),
                          itemCount: availableItems.length,
                          itemBuilder: (context, index) {
                            final item = availableItems[index];
                            return Container(
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceWhite,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppTheme.lightBrown.withOpacity(0.2),
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                      ),
                                      child: item.imageUrl.isNotEmpty
                                          ? ClipRRect(
                                              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                              child: Image.network(
                                                item.imageUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) =>
                                                    const Center(child: FaIcon(FontAwesomeIcons.mugHot, color: AppTheme.primaryBrown, size: 32)),
                                              ),
                                            )
                                          : const Center(child: FaIcon(FontAwesomeIcons.mugHot, color: AppTheme.primaryBrown, size: 32)),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '৳${item.price.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.primaryBrown,
                                                fontSize: 14,
                                              ),
                                            ),
                                            ElevatedButton(
                                              onPressed: () => widget.onAddToCart(item),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppTheme.primaryBrown,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                minimumSize: const Size(0, 28),
                                              ),
                                              child: const Text('Add', style: TextStyle(fontSize: 12)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
    );
  }

  Widget _buildCategoryChip(String label, String id) {
    bool isSelected = _selectedCategory == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: AppTheme.accentGold,
        backgroundColor: AppTheme.surfaceWhite,
        labelStyle: TextStyle(
          color: isSelected ? AppTheme.primaryBrown : AppTheme.textDark,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (selected) {
          setState(() {
            _selectedCategory = id;
          });
        },
      ),
    );
  }
}
