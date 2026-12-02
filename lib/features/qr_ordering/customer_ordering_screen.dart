import 'dart:async';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../models/table_request_model.dart';
import '../../services/menu/menu_service.dart';
import '../../services/order/order_service.dart';
import '../../services/promo/promo_code_service.dart';
import '../../services/table/table_request_service.dart';
import '../../services/utils/pdf_font_helper.dart';
import '../../shared/widgets/cached_image_widget.dart';

class CustomerOrderingScreen extends StatefulWidget {
  final String tableId;
  final String cardCode;

  const CustomerOrderingScreen({super.key, required this.tableId, this.cardCode = ''});

  @override
  State<CustomerOrderingScreen> createState() => _CustomerOrderingScreenState();
}

class _CustomerOrderingScreenState extends State<CustomerOrderingScreen> {
  final OrderService _orderService = OrderService();
  final PromoCodeService _promoService = PromoCodeService();
  final TableRequestService _tableRequestService = TableRequestService();
  final Uuid _uuid = const Uuid();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _promoController = TextEditingController();
  final TextEditingController _orderNoteController = TextEditingController();
  bool _isNameEntered = false;
  bool _justSubmitted = false;
  bool _isAddingMoreItems = false;
  OrderModel? _activeOrderForAdd;
  OrderModel? _submittedOrder;
  
  bool _isBangla = false;
  bool _isLoadingTable = true;
  String? _tableError;
  int _tableNumber = 1;
  String _tableName = 'Table';
  String? _tableShopId;

  List<TableModel> _availableTables = [];
  TableModel? _selectedTable;

  int _customerLoyaltyPoints = 0;
  double _discountPercentage = 0.0;

  String? _appliedPromoCode;
  double _promoDiscountAmount = 0.0;
  String? _promoError;
  bool _isApplyingPromo = false;
  String _selectedPaymentMethod = 'cash';

  final ValueNotifier<Map<String, OrderItemModel>> _cartNotifier = ValueNotifier({});

  String _tr(String en, String bn) => _isBangla ? bn : en;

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
        final tables = snapshot.docs
            .map((doc) => TableModel.fromMap(doc.data(), docId: doc.id))
            .where((t) => t.id.isNotEmpty)
            .toList()
          ..sort((a, b) => a.tableNumber.compareTo(b.tableNumber));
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
    _promoController.dispose();
    _orderNoteController.dispose();
    _cartNotifier.dispose();
    super.dispose();
  }

  String _cartKey(String itemId, {String? size, String? temp, String? sugar, String? note}) {
    return '$itemId|${size ?? ''}|${temp ?? ''}|${sugar ?? ''}|${note ?? ''}';
  }

  void _addToCart(
    MenuItemModel item, {
    String? size,
    String? temperature,
    String? sugarLevel,
    String? note,
    double extraPrice = 0.0,
  }) {
    final key = _cartKey(
      item.id,
      size: size,
      temp: temperature,
      sugar: sugarLevel,
      note: note,
    );
    final currentCart = Map<String, OrderItemModel>.from(_cartNotifier.value);
    if (currentCart.containsKey(key)) {
      final existing = currentCart[key]!;
      currentCart[key] = OrderItemModel(
        menuItemId: item.id,
        name: item.name,
        price: existing.price,
        quantity: existing.quantity + 1,
        size: existing.size,
        temperature: existing.temperature,
        sugarLevel: existing.sugarLevel,
        note: existing.note,
      );
    } else {
      currentCart[key] = OrderItemModel(
        menuItemId: item.id,
        name: item.name,
        price: item.price + extraPrice,
        quantity: 1,
        size: size,
        temperature: temperature,
        sugarLevel: sugarLevel,
        note: note,
      );
    }
    _cartNotifier.value = currentCart;
    _recalculatePromoIfApplied();
  }

  void _incrementCartKey(String key) {
    final currentCart = Map<String, OrderItemModel>.from(_cartNotifier.value);
    if (currentCart.containsKey(key)) {
      final existing = currentCart[key]!;
      currentCart[key] = OrderItemModel(
        menuItemId: existing.menuItemId,
        name: existing.name,
        price: existing.price,
        quantity: existing.quantity + 1,
        size: existing.size,
        temperature: existing.temperature,
        sugarLevel: existing.sugarLevel,
        note: existing.note,
      );
      _cartNotifier.value = currentCart;
      _recalculatePromoIfApplied();
    }
  }

  void _removeFromCart(String key) {
    final currentCart = Map<String, OrderItemModel>.from(_cartNotifier.value);
    if (currentCart.containsKey(key)) {
      if (currentCart[key]!.quantity > 1) {
        final existing = currentCart[key]!;
        currentCart[key] = OrderItemModel(
          menuItemId: existing.menuItemId,
          name: existing.name,
          price: existing.price,
          quantity: existing.quantity - 1,
          size: existing.size,
          temperature: existing.temperature,
          sugarLevel: existing.sugarLevel,
          note: existing.note,
        );
      } else {
        currentCart.remove(key);
      }
    }
    _cartNotifier.value = currentCart;
    _recalculatePromoIfApplied();
  }

  Future<void> _recalculatePromoIfApplied() async {
    if (_appliedPromoCode == null || _appliedPromoCode!.isEmpty) return;
    if (_cartNotifier.value.isEmpty) {
      setState(() {
        _appliedPromoCode = null;
        _promoDiscountAmount = 0.0;
        _promoError = null;
      });
      return;
    }
    try {
      final res = await _promoService.validateAndCalculate(
        _appliedPromoCode!,
        _subtotalPrice,
        _tableShopId ?? 'default_shop',
      );
      if (mounted) {
        setState(() {
          _promoDiscountAmount = res.discountAmount;
          _promoError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _promoDiscountAmount = 0.0;
          _promoError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _applyPromoCodeInput() async {
    final code = _promoController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _isApplyingPromo = true;
      _promoError = null;
    });
    try {
      final res = await _promoService.validateAndCalculate(
        code,
        _subtotalPrice,
        _tableShopId ?? 'default_shop',
      );
      if (mounted) {
        setState(() {
          _appliedPromoCode = res.promo.code;
          _promoDiscountAmount = res.discountAmount;
          _isApplyingPromo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'Promo ${res.promo.code} applied! Saved Tk ${res.discountAmount.toStringAsFixed(0)}',
                'প্রমো ${res.promo.code} অ্যাপ্লাই হয়েছে! ছাড়: ৳${res.discountAmount.toStringAsFixed(0)}',
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _appliedPromoCode = null;
          _promoDiscountAmount = 0.0;
          _promoError = e.toString().replaceFirst('Exception: ', '');
          _isApplyingPromo = false;
        });
      }
    }
  }

  void _handleQuickAddToCart(MenuItemModel item) {
    _addToCart(item);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_tr('${item.name} added to cart', '${item.name} কার্টে যোগ করা হয়েছে')),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showCustomizeItemDialog(MenuItemModel item) {
    String selectedSize = 'Regular';
    String selectedTemp = 'Hot';
    String selectedSugar = 'Normal';
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final double extra = selectedSize == 'Large' ? 40.0 : 0.0;
          return AlertDialog(
            title: Text(
              item.name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryBrown,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.description.isNotEmpty) ...[
                    Text(
                      item.description,
                      style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(_tr('Size', 'সাইজ'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(_tr('Regular', 'রেগুলার')),
                        selected: selectedSize == 'Regular',
                        onSelected: (_) => setDialogState(() => selectedSize = 'Regular'),
                      ),
                      ChoiceChip(
                        label: Text(_tr('Large (+Tk 40)', 'লার্জ (+৳৪০)')),
                        selected: selectedSize == 'Large',
                        onSelected: (_) => setDialogState(() => selectedSize = 'Large'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(_tr('Temperature', 'তাপমাত্রা'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['Hot', 'Iced']
                        .map((t) => ChoiceChip(
                              label: Text(t),
                              selected: selectedTemp == t,
                              onSelected: (_) => setDialogState(() => selectedTemp = t),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(_tr('Sugar Level', 'চিনির পরিমাণ'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['Normal', 'Less Sugar', 'No Sugar']
                        .map((s) => ChoiceChip(
                              label: Text(s),
                              selected: selectedSugar == s,
                              onSelected: (_) => setDialogState(() => selectedSugar = s),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    decoration: InputDecoration(
                      labelText: _tr('Special Note (Optional)', 'বিশেষ নোট (ঐচ্ছিক)'),
                      hintText: _tr('e.g. Less ice, extra foam', 'যেমন: বরফ কম, ফোম বেশি'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('Cancel', 'বাতিল')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBrown,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  _addToCart(
                    item,
                    size: selectedSize,
                    temperature: selectedTemp,
                    sugarLevel: selectedSugar,
                    note: noteController.text.trim(),
                    extraPrice: extra,
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_tr('${item.name} added to cart', '${item.name} কার্টে যোগ হয়েছে')),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
                child: Text(
                  '${_tr('Add', 'যোগ করুন')} • Tk ${(item.price + extra).toStringAsFixed(0)}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _sendTableRequest(String type) async {
    try {
      final req = TableRequestModel(
        id: _uuid.v4(),
        shopId: _tableShopId ?? 'default_shop',
        tableNumber: _tableNumber,
        tableName: _tableName,
        requestType: type,
        status: 'pending',
        createdAt: DateTime.now(),
      );
      await _tableRequestService.sendRequest(req);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                '${req.label} sent to staff!',
                '${req.label} স্টাফদের কাছে পাঠানো হয়েছে!',
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _showWaiterAssistSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _tr('Table Service • $_tableName', 'টেবিল সার্ভিস • $_tableName'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryBrown,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.accentGold,
                child: Icon(Icons.room_service, color: AppTheme.primaryBrown),
              ),
              title: Text(_tr('Call Waiter', 'ওয়েটার ডাকুন')),
              subtitle: Text(_tr('Need assistance at your table', 'টেবিলে সহায়তার জন্য ডাকুন')),
              onTap: () {
                Navigator.pop(ctx);
                _sendTableRequest('call_waiter');
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.lightBlueAccent,
                child: Icon(Icons.water_drop, color: Colors.white),
              ),
              title: Text(_tr('Request Water', 'পানি দিন')),
              subtitle: Text(_tr('Ask staff for drinking water', 'খাবার পানির জন্য অনুরোধ করুন')),
              onTap: () {
                Navigator.pop(ctx);
                _sendTableRequest('water');
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.green,
                child: Icon(Icons.receipt_long, color: Colors.white),
              ),
              title: Text(_tr('Request Bill', 'বিল দিন')),
              subtitle: Text(_tr('Ask staff to bring the bill', 'বিল পরিশোধের জন্য ডাকুন')),
              onTap: () {
                Navigator.pop(ctx);
                _sendTableRequest('request_bill');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSplitBillDialog(double totalAmount) {
    int people = 2;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final perPerson = totalAmount / people;
          return AlertDialog(
            title: Text(
              _tr('Split Bill Calculator', 'বিল ভাগ করুন'),
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryBrown),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${_tr('Total Bill', 'মোট বিল')}: Tk ${totalAmount.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: people > 2 ? () => setDialogState(() => people--) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '$people ${_tr('People', 'জন')}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      onPressed: people < 20 ? () => setDialogState(() => people++) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundCream,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_tr('Per Person:', 'জনপ্রতি:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        'Tk ${perPerson.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryBrown,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('Close', 'বন্ধ করুন')),
              ),
            ],
          );
        },
      ),
    );
  }

  double get _subtotalPrice {
    double total = 0.0;
    _cartNotifier.value.forEach((key, item) {
      total += item.price * item.quantity;
    });
    return total;
  }

  double get _loyaltyDiscountAmount {
    return _subtotalPrice * _discountPercentage;
  }

  double get _totalDiscountAmount {
    final combined = _loyaltyDiscountAmount + _promoDiscountAmount;
    return combined > _subtotalPrice ? _subtotalPrice : combined;
  }

  double get _totalPrice {
    return (_subtotalPrice - _totalDiscountAmount).clamp(0.0, double.infinity);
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
    if (_cartNotifier.value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tr('Your cart is empty!', 'আপনার কার্ট খালি!'))),
      );
      return;
    }
    if (_cartNotifier.value.length > 30) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr(
            'Maximum 30 distinct items allowed per order!',
            'প্রতি অর্ডারে সর্বোচ্চ ৩০টি ভিন্ন আইটেম যোগ করা যাবে!',
          )),
        ),
      );
      return;
    }

    if (_isAddingMoreItems && _activeOrderForAdd != null) {
      try {
        await _orderService.addItemsToOrder(
          _activeOrderForAdd!,
          _cartNotifier.value.values.toList(),
          _subtotalPrice,
        );
        setState(() {
          _cartNotifier.value = {};
          _isAddingMoreItems = false;
          _activeOrderForAdd = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_tr(
                'Items added to your active order!',
                'আপনার চলমান অর্ডারে আইটেম যোগ হয়েছে!',
              )),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error adding items: $e')),
          );
        }
      }
      return;
    }

    final customerName = _nameController.text.trim().isEmpty
        ? 'Guest (Table $_tableNumber)'
        : _nameController.text.trim();

    OrderModel order = OrderModel(
      id: _uuid.v4(),
      shopId: _tableShopId ?? 'default_shop',
      tableNumber: _tableNumber,
      customerName: customerName,
      items: _cartNotifier.value.values.toList(),
      subtotalPrice: _subtotalPrice,
      discountAmount: _totalDiscountAmount,
      promoCode: _appliedPromoCode,
      totalPrice: _totalPrice,
      status: 'pending',
      paymentStatus: 'cash_due',
      paymentMethod: _selectedPaymentMethod,
      orderNote: _orderNoteController.text.trim().isNotEmpty
          ? _orderNoteController.text.trim()
          : null,
      createdAt: DateTime.now(),
    );

    try {
      await _orderService.createOrder(order, tableId: widget.tableId);
      if (_appliedPromoCode != null && _appliedPromoCode!.isNotEmpty) {
        await _promoService.incrementUsage(_appliedPromoCode!);
      }
      setState(() {
        _cartNotifier.value = {};
        _justSubmitted = true;
        _submittedOrder = order;
        _appliedPromoCode = null;
        _promoDiscountAmount = 0.0;
        _promoController.clear();
        _orderNoteController.clear();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('Order placed successfully!', 'অর্ডার সফলভাবে সম্পন্ন হয়েছে!')),
            backgroundColor: Colors.green,
          ),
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
    final shopName = _tableName;
    final doc = await PdfFontHelper.buildPosReceiptPdf(
      order,
      shopName,
      subtitle: 'CUSTOMER ORDER RECEIPT',
      tableLabelOverride: 'Table: $_tableName',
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          height: MediaQuery.of(ctx).size.height * 0.85,
          decoration: const BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: _buildCartPanel(
            isModal: true,
            onClose: () => Navigator.pop(ctx),
            onStateChange: () => setModalState(() {}),
          ),
        ),
      ),
    );
  }

  Widget _buildCartPanel({
    bool isModal = false,
    VoidCallback? onClose,
    VoidCallback? onStateChange,
  }) {
    return ValueListenableBuilder<Map<String, OrderItemModel>>(
      valueListenable: _cartNotifier,
      builder: (context, cart, child) {
        final entries = cart.entries.toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primaryBrown,
                borderRadius: isModal
                    ? const BorderRadius.vertical(top: Radius.circular(20))
                    : BorderRadius.zero,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isAddingMoreItems
                        ? _tr('Add Items to Order', 'অর্ডারে আরও যোগ করুন')
                        : _tr('Current Order / Cart', 'আপনার অর্ডার / কার্ট'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Row(
                    children: [
                      if (_customerLoyaltyPoints > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGold,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '⭐ $_customerLoyaltyPoints Pts',
                            style: const TextStyle(
                              color: AppTheme.primaryBrown,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      if (isModal && onClose != null)
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: onClose,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text(
                        _tr('Your cart is empty', 'আপনার কার্ট খালি'),
                        style: const TextStyle(color: AppTheme.lightBrown),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final key = entries[index].key;
                        final cartItem = entries[index].value;
                        final custom = cartItem.customizationSummary;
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
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    if (custom.isNotEmpty)
                                      Text(
                                        custom,
                                        style: const TextStyle(
                                          color: AppTheme.primaryBrown,
                                          fontSize: 11,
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
                                      _removeFromCart(key);
                                      onStateChange?.call();
                                    },
                                  ),
                                  Text(
                                    '${cartItem.quantity}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline, size: 20),
                                    onPressed: () {
                                      _incrementCartKey(key);
                                      onStateChange?.call();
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_isAddingMoreItems) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _promoController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              hintText: _tr('Promo Code', 'প্রমো কোড দিন'),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: const OutlineInputBorder(),
                              errorText: _promoError,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _isApplyingPromo
                              ? null
                              : () async {
                                  await _applyPromoCodeInput();
                                  onStateChange?.call();
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryBrown,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          child: _isApplyingPromo
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(_tr('Apply', 'অ্যাপ্লাই')),
                        ),
                      ],
                    ),
                    if (_appliedPromoCode != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Chip(
                            label: Text(
                              '$_appliedPromoCode (-Tk ${_promoDiscountAmount.toStringAsFixed(0)})',
                              style: const TextStyle(fontSize: 12, color: Colors.green),
                            ),
                            backgroundColor: Colors.green.withOpacity(0.1),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () {
                              setState(() {
                                _appliedPromoCode = null;
                                _promoDiscountAmount = 0.0;
                                _promoController.clear();
                              });
                              onStateChange?.call();
                            },
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _orderNoteController,
                      decoration: InputDecoration(
                        hintText: _tr('Kitchen Note (Optional)', 'কিচেনের জন্য নোট (ঐচ্ছিক)'),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildPaymentChip('cash', _tr('Cash', 'ক্যাশ'), Icons.payments, onStateChange),
                          const SizedBox(width: 6),
                          _buildPaymentChip('bkash', 'bKash', Icons.phone_android, onStateChange),
                          const SizedBox(width: 6),
                          _buildPaymentChip('nagad', 'Nagad', Icons.account_balance_wallet, onStateChange),
                          const SizedBox(width: 6),
                          _buildPaymentChip('card', _tr('Card', 'কার্ড'), Icons.credit_card, onStateChange),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_totalDiscountAmount > 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_tr('Subtotal', 'সাবটোটাল')}: Tk ${_subtotalPrice.toStringAsFixed(0)}',
                          style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13),
                        ),
                        Text(
                          '${_tr('Discount', 'ডিসকাউন্ট')}: -Tk ${_totalDiscountAmount.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _tr('Total:', 'মোট:'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      if (isModal && onClose != null) onClose();
                      _checkout();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      _isAddingMoreItems
                          ? _tr('Add to Active Order', 'চলমান অর্ডারে যোগ করুন')
                          : _tr(
                              'Place Order (${_selectedPaymentMethod.toUpperCase()})',
                              'অর্ডার কনফার্ম করুন (${_selectedPaymentMethod.toUpperCase()})',
                            ),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPaymentChip(
    String value,
    String label,
    IconData icon,
    VoidCallback? onStateChange,
  ) {
    final selected = _selectedPaymentMethod == value;
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? Colors.white : AppTheme.primaryBrown,
      ),
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.primaryBrown,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.textDark,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        setState(() => _selectedPaymentMethod = value);
        onStateChange?.call();
      },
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.qr_code_2_rounded, size: 72, color: Colors.redAccent),
                  const SizedBox(height: 16),
                  Text(
                    _tableError!,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _tr(
                      'This table QR may have been deleted or updated. Please select an active table or ask staff for assistance.',
                      'এই টেবিলের QR কোডটি ডিলিট বা পরিবর্তন করা হয়ে থাকতে পারে। অনুগ্রহ করে সক্রিয় টেবিল বাছাই করুন।',
                    ),
                    style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _isLoadingTable = true;
                            _tableError = null;
                          });
                          _fetchTableDetails();
                        },
                        icon: const Icon(Icons.refresh),
                        label: Text(_tr('Retry', 'আবার চেষ্টা করুন')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/order'),
                        icon: const Icon(Icons.table_restaurant),
                        label: Text(_tr('Select Active Table', 'অন্য টেবিল বাছাই করুন')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('$_tableName • ${_tr('Direct Ordering', 'সরাসরি অর্ডার')}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.room_service_outlined),
            tooltip: _tr('Call Waiter / Bill', 'ওয়েটার / বিল ডাকুন'),
            onPressed: _showWaiterAssistSheet,
          ),
          TextButton(
            onPressed: () => setState(() => _isBangla = !_isBangla),
            child: Text(
              _isBangla ? 'EN' : 'বাংলা',
              style: const TextStyle(
                color: AppTheme.accentGold,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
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
            final matchesShop = _tableShopId == null ||
                _tableShopId!.isEmpty ||
                order.shopId == _tableShopId;
            if (matchesShop &&
                order.status != 'completed' &&
                order.status != 'delivered' &&
                order.status != 'cancelled') {
              activeOrder = order;
              break;
            }
          }

          if (_justSubmitted && _submittedOrder != null) {
            return SizedBox.expand(child: _buildOrderConfirmationPage(_submittedOrder!));
          }

          if (activeOrder != null && !_isAddingMoreItems) {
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
                            child: Text(
                              _tr('Start Ordering with Rewards', 'অর্ডার শুরু করুন'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _nameController.text = 'Guest';
                              _isNameEntered = true;
                            });
                          },
                          child: Text(
                            _tr('Continue as Guest (No Name Needed)', 'গেস্ট হিসেবে অর্ডার করুন'),
                            style: const TextStyle(color: AppTheme.lightBrown),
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
                onAddToCart: _handleQuickAddToCart,
                onCustomize: _showCustomizeItemDialog,
                isBangla: _isBangla,
              );

              return SizedBox.expand(
                child: isDesktop
                    ? Row(
                        children: [
                          Expanded(flex: 2, child: menuWidget),
                          Container(
                            width: 390,
                            decoration: const BoxDecoration(
                              color: AppTheme.surfaceWhite,
                              border: Border(
                                left: BorderSide(color: Color(0xFFE0E0E0), width: 1),
                              ),
                            ),
                            child: _buildCartPanel(),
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
              const SizedBox(height: 24),
              const Divider(height: 20),
              const Text(
                'Developer: Partho Sarker',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryBrown,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () async {
                  final uri = Uri.parse('mailto:sarkerpartho88@gmail.com');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
                child: const Text(
                  'যোগাযোগ: sarkerpartho88@gmail.com',
                  style: TextStyle(fontSize: 11, color: AppTheme.lightBrown, decoration: TextDecoration.underline),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () async {
                  final uri = Uri.parse('https://cafeprofile.auqalife.com');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: const Text(
                  'আপনার শপের জন্য ফ্রীতে ডাইনলোড করুন',
                  style: TextStyle(fontSize: 11, color: AppTheme.primaryBrown, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                  textAlign: TextAlign.center,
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
                    Text(_tr('Ordered Items:', 'অর্ডারকৃত আইটেম:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...order.items.map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('• ${item.name} x ${item.quantity}'),
                                    if (item.customizationSummary.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 10),
                                        child: Text(
                                          item.customizationSummary,
                                          style: const TextStyle(fontSize: 11, color: AppTheme.lightBrown),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text('Tk ${(item.price * item.quantity).toStringAsFixed(0)}'),
                            ],
                          ),
                        )),
                    const Divider(height: 24),
                    if (order.discountAmount > 0) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            order.promoCode != null
                                ? '${_tr('Promo', 'প্রমো')} (${order.promoCode}):'
                                : _tr('Discount:', 'ডিসকাউন্ট:'),
                            style: const TextStyle(color: Colors.green, fontSize: 13),
                          ),
                          Text(
                            '-Tk ${order.discountAmount.toStringAsFixed(0)}',
                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_tr('Total', 'মোট')} (${order.paymentMethod.toUpperCase()}):',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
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
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isAddingMoreItems = true;
                          _activeOrderForAdd = order;
                        });
                      },
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: Text(_tr('Add Items', 'আরও যোগ')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryBrown,
                        side: const BorderSide(color: AppTheme.primaryBrown),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showSplitBillDialog(order.totalPrice),
                      icon: const Icon(Icons.call_split, size: 18),
                      label: Text(_tr('Split Bill', 'বিল ভাগ')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryBrown,
                        side: const BorderSide(color: AppTheme.primaryBrown),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _showWaiterAssistSheet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBrown,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.room_service, size: 18),
                      label: Text(_tr('Call Waiter / Bill', 'ওয়েটার / বিল')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _downloadReceipt(order),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentGold,
                        foregroundColor: AppTheme.primaryBrown,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.download, size: 18),
                      label: Text(_tr('Receipt', 'রিসিপ্ট')),
                    ),
                  ),
                ],
              ),
              if (order.status == 'pending') ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(_tr('Cancel Order?', 'অর্ডার বাতিল করবেন?')),
                        content: Text(_tr(
                          'Your order has not started cooking yet. Are you sure you want to cancel?',
                          'আপনার অর্ডারটি এখনো তৈরি শুরু হয়নি। আপনি কি বাতিল করতে চান?',
                        )),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(_tr('No', 'না')),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(_tr('Yes, Cancel', 'হ্যাঁ, বাতিল')),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await _orderService.cancelPendingOrder(order, tableId: widget.tableId);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(_tr('Order cancelled.', 'অর্ডার বাতিল করা হয়েছে।'))),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 18),
                  label: Text(
                    _tr('Cancel Order (Before Cooking)', 'অর্ডার বাতিল করুন'),
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ],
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
  final Function(MenuItemModel) onCustomize;
  final bool isBangla;

  const CustomerMenuSection({
    super.key,
    required this.shopId,
    required this.onAddToCart,
    required this.onCustomize,
    this.isBangla = false,
  });

  @override
  State<CustomerMenuSection> createState() => _CustomerMenuSectionState();
}

class _CustomerMenuSectionState extends State<CustomerMenuSection> {
  final MenuService _menuService = MenuService();
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'all';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
              final matchesCat = _selectedCategory == 'all' || item.categoryId == _selectedCategory;
              final matchesSearch = _searchQuery.isEmpty ||
                  item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  item.description.toLowerCase().contains(_searchQuery.toLowerCase());
              return matchesCat && matchesSearch;
            }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    decoration: InputDecoration(
                      hintText: widget.isBangla ? 'মেনু খুঁজুন...' : 'Search coffee, snacks...',
                      prefixIcon: const Icon(Icons.search, color: AppTheme.lightBrown),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: AppTheme.surfaceWhite,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _buildCategoryChip(widget.isBangla ? 'সব' : 'All', 'all'),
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
                            return InkWell(
                              onTap: () => widget.onCustomize(item),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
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
                                      child: CachedImageWidget(
                                        imageUrl: item.imageUrl,
                                        fit: BoxFit.cover,
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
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
