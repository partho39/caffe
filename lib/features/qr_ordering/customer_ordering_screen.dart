import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/theme/app_theme.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/order_model.dart';
import '../../services/menu/menu_service.dart';
import '../../services/order/order_service.dart';
import '../../shared/widgets/web_ad_widget.dart';

class CustomerOrderingScreen extends StatefulWidget {
  final int tableNumber;

  const CustomerOrderingScreen({super.key, required this.tableNumber});

  @override
  State<CustomerOrderingScreen> createState() => _CustomerOrderingScreenState();
}

class _CustomerOrderingScreenState extends State<CustomerOrderingScreen> {
  final MenuService _menuService = MenuService();
  final OrderService _orderService = OrderService();
  final Uuid _uuid = const Uuid();

  final TextEditingController _nameController = TextEditingController();
  bool _isNameEntered = false;

  final Map<String, OrderItemModel> _cart = {};
  String? _selectedCategory;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _addToCart(MenuItemModel item) {
    setState(() {
      if (_cart.containsKey(item.id)) {
        final existing = _cart[item.id]!;
        _cart[item.id] = OrderItemModel(
          menuItemId: item.id,
          name: item.name,
          price: item.price,
          quantity: existing.quantity + 1,
        );
      } else {
        _cart[item.id] = OrderItemModel(
          menuItemId: item.id,
          name: item.name,
          price: item.price,
          quantity: 1,
        );
      }
    });
  }

  void _removeFromCart(String itemId) {
    setState(() {
      if (_cart.containsKey(itemId)) {
        if (_cart[itemId]!.quantity > 1) {
          final existing = _cart[itemId]!;
          _cart[itemId] = OrderItemModel(
            menuItemId: existing.menuItemId,
            name: existing.name,
            price: existing.price,
            quantity: existing.quantity - 1,
          );
        } else {
          _cart.remove(itemId);
        }
      }
    });
  }

  double get _totalPrice {
    double total = 0.0;
    _cart.forEach((key, item) {
      total += item.price * item.quantity;
    });
    return total;
  }

  int get _totalItemsCount {
    int count = 0;
    _cart.forEach((key, item) {
      count += item.quantity;
    });
    return count;
  }

  Future<void> _checkout() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name to order!')),
      );
      return;
    }
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your cart is empty!')),
      );
      return;
    }

    OrderModel order = OrderModel(
      id: _uuid.v4(),
      tableNumber: widget.tableNumber,
      customerName: _nameController.text.trim(),
      items: _cart.values.toList(),
      totalPrice: _totalPrice,
      status: 'pending',
      paymentStatus: 'cash_due',
      createdAt: DateTime.now(),
    );

    try {
      await _orderService.createOrder(order);
      setState(() {
        _cart.clear();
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

  void _showCartBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.75,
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
                child: _cart.isEmpty
                    ? const Center(
                        child: Text(
                          'Your cart is empty',
                          style: TextStyle(color: AppTheme.lightBrown),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _cart.values.length,
                        itemBuilder: (context, index) {
                          final cartItem = _cart.values.toList()[index];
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
                                      onPressed: () {
                                        _removeFromCart(cartItem.menuItemId);
                                        setModalState(() {});
                                        setState(() {});
                                      },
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
                                        setModalState(() {});
                                        setState(() {});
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
        ),
      ),
    );
  }

  Widget _buildCategoryBar() {
    return StreamBuilder<List<CategoryModel>>(
      stream: _menuService.getCategories(),
      builder: (context, snapshot) {
        final categories = snapshot.data ?? [];
        return Container(
          height: 65,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: FilterChip(
                  label: const Text('All'),
                  selected: _selectedCategory == null,
                  onSelected: (val) {
                    setState(() {
                      _selectedCategory = null;
                    });
                  },
                  backgroundColor: AppTheme.surfaceWhite,
                  selectedColor: AppTheme.primaryBrown,
                  labelStyle: TextStyle(
                    color: _selectedCategory == null ? Colors.white : AppTheme.textDark,
                    fontWeight: FontWeight.bold,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: _selectedCategory == null ? AppTheme.primaryBrown : AppTheme.lightBrown.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ),
              ...categories.map((cat) {
                final isSelected = _selectedCategory == cat.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: FilterChip(
                    label: Text(cat.name),
                    selected: isSelected,
                    onSelected: (val) {
                      setState(() {
                        _selectedCategory = cat.id;
                      });
                    },
                    backgroundColor: AppTheme.surfaceWhite,
                    selectedColor: AppTheme.primaryBrown,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textDark,
                      fontWeight: FontWeight.bold,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected ? AppTheme.primaryBrown : AppTheme.lightBrown.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuGrid() {
    return StreamBuilder<List<MenuItemModel>>(
      stream: _menuService.getMenuItems(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.coffee_outlined, size: 64, color: AppTheme.lightBrown.withValues(alpha: 0.5)),
                const SizedBox(height: 12),
                const Text(
                  'No menu items available.',
                  style: TextStyle(color: AppTheme.lightBrown, fontSize: 16),
                ),
              ],
            ),
          );
        }

        var items = snapshot.data!.where((item) => item.isAvailable).toList();

        if (_selectedCategory != null) {
          items = items.where((item) => item.categoryId == _selectedCategory).toList();
        }

        if (items.isEmpty) {
          return const Center(
            child: Text(
              'No items in this category.',
              style: TextStyle(color: AppTheme.lightBrown, fontSize: 16),
            ),
          );
        }

        bool showAds = kIsWeb;
        int adInterval = 3;
        int totalAds = showAds ? items.length ~/ adInterval : 0;
        int totalCount = items.length + totalAds;

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 0.94,
          ),
          itemCount: totalCount,
          itemBuilder: (context, index) {
            bool isAdSlot = showAds && (index > 0 && (index + 1) % (adInterval + 1) == 0);
            if (isAdSlot) {
              return const WebAdWidget();
            }

            int adCountBefore = showAds ? (index / (adInterval + 1)).floor() : 0;
            int itemIndex = index - adCountBefore;
            if (itemIndex >= items.length) {
              itemIndex = items.length - 1;
            }
            final item = items[itemIndex];
            return Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.3), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryBrown.withValues(alpha: 0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 110,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.primaryBrown,
                              AppTheme.lightBrown,
                              AppTheme.accentGold,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: item.imageUrl.isNotEmpty
                            ? Image.network(
                                item.imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceWhite.withValues(alpha: 0.95),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.15),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(Icons.coffee, size: 28, color: AppTheme.primaryBrown),
                                  ),
                                ),
                              )
                            : Center(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceWhite.withValues(alpha: 0.95),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.15),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(Icons.coffee, size: 28, color: AppTheme.primaryBrown),
                                ),
                              ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 10, right: 10, top: 10, bottom: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppTheme.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tk ${item.price.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: AppTheme.primaryBrown,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 32,
                            child: ElevatedButton(
                              onPressed: () => _addToCart(item),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryBrown,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_shopping_cart, size: 13),
                                  SizedBox(width: 4),
                                  Text('Add to Cart', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Table ${widget.tableNumber} • QR Ordering'),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart),
                onPressed: _showCartBottomSheet,
                tooltip: 'View Cart',
              ),
              if (_cart.isNotEmpty)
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
          ),
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () => context.go('/login'),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('tableNumber', isEqualTo: widget.tableNumber)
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

          if (activeOrder != null) {
            return SizedBox.expand(child: _buildActiveOrderStatusView(activeOrder));
          }

          if (!_isNameEntered) {
            return SizedBox.expand(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 400),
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
                        const Icon(Icons.coffee, size: 64, color: AppTheme.primaryBrown),
                        const SizedBox(height: 16),
                        Text(
                          'Welcome to Table ${widget.tableNumber}',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryBrown,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Please enter your name to view menu & order',
                          style: TextStyle(color: AppTheme.lightBrown),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Your Name (Mandatory)',
                            prefixIcon: Icon(Icons.person, color: AppTheme.lightBrown),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              if (_nameController.text.trim().isNotEmpty) {
                                setState(() {
                                  _isNameEntered = true;
                                });
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter your name!')),
                                );
                              }
                            },
                            child: const Text('Start Ordering'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          // Menu & Cart Ordering View wrapped in SizedBox.expand
          return LayoutBuilder(
            builder: (context, constraints) {
              bool isDesktop = constraints.maxWidth >= 800;

              Widget menuWidget = Column(
                children: [
                  _buildCategoryBar(),
                  Expanded(child: _buildMenuGrid()),
                ],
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
                                  child: const Text(
                                    'Current Order / Cart',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _cart.isEmpty
                                      ? const Center(
                                          child: Text(
                                            'Your cart is empty',
                                            style: TextStyle(color: AppTheme.lightBrown),
                                          ),
                                        )
                                      : ListView.builder(
                                          padding: const EdgeInsets.all(16),
                                          itemCount: _cart.values.length,
                                          itemBuilder: (context, index) {
                                            final cartItem = _cart.values.toList()[index];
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
                          if (_cart.isNotEmpty)
                            Positioned(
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
                color: Colors.black.withOpacity(0.08),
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
                'Table ${order.tableNumber} - Active Order',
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
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Order Status:', style: TextStyle(fontWeight: FontWeight.bold)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(order.status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            order.status.toUpperCase(),
                            style: TextStyle(
                              color: _getStatusColor(order.status),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Items:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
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
              const Text(
                'Your order is being prepared by our kitchen. Please wait at your table!',
                style: TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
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
