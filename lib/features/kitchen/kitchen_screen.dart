import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../services/order/order_service.dart';
import '../../services/utils/sound_service.dart';

class KitchenScreen extends StatefulWidget {
  const KitchenScreen({super.key});

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  final OrderService _orderService = OrderService();
  int _lastPendingCount = 0;
  String _statusFilter = 'all';
  bool _soundEnabled = true;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatElapsed(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ${diff.inMinutes % 60}m';
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange.shade700;
      case 'cooking':
        return Colors.blue.shade700;
      case 'ready':
        return Colors.purple.shade700;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StreamBuilder<List<OrderModel>>(
        stream: _orderService.getOrders(),
        builder: (context, snapshot) {
          final allOrders = snapshot.data ?? [];
          final kitchenOrders = allOrders
              .where((o) =>
                  o.status == 'pending' || o.status == 'cooking' || o.status == 'ready')
              .toList();

          final pendingCount = kitchenOrders.where((o) => o.status == 'pending').length;
          final cookingCount = kitchenOrders.where((o) => o.status == 'cooking').length;
          final readyCount = kitchenOrders.where((o) => o.status == 'ready').length;

          if (pendingCount > _lastPendingCount && _soundEnabled) {
            SoundService.playNotificationSound();
          }
          _lastPendingCount = pendingCount;

          final filteredOrders = _statusFilter == 'all'
              ? kitchenOrders
              : kitchenOrders.where((o) => o.status == _statusFilter).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kitchen Display (KDS)',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        'অর্ডার প্রিপারেশন ও লাইভ টাইমার',
                        style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                      ),
                    ],
                  ),
                  IconButton.filledTonal(
                    onPressed: () => setState(() => _soundEnabled = !_soundEnabled),
                    style: IconButton.styleFrom(
                      backgroundColor: _soundEnabled
                          ? AppTheme.primaryBrown.withOpacity(0.1)
                          : Colors.grey.withOpacity(0.15),
                    ),
                    icon: Icon(
                      _soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                      color: _soundEnabled ? AppTheme.primaryBrown : Colors.grey,
                    ),
                    tooltip: _soundEnabled ? 'Mute Alert' : 'Enable Alert',
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Status Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('all', 'All (${kitchenOrders.length})', AppTheme.primaryBrown),
                    const SizedBox(width: 8),
                    _buildFilterChip('pending', 'Pending ($pendingCount)', Colors.orange.shade700),
                    const SizedBox(width: 8),
                    _buildFilterChip('cooking', 'Cooking ($cookingCount)', Colors.blue.shade700),
                    const SizedBox(width: 8),
                    _buildFilterChip('ready', 'Ready ($readyCount)', Colors.purple.shade700),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Content
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : filteredOrders.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.soup_kitchen_outlined,
                                  size: 54,
                                  color: AppTheme.lightBrown.withOpacity(0.55),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'All orders completed! Kitchen is clear ☕',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.lightBrown,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.only(bottom: 16),
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 380,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              mainAxisExtent: 320,
                            ),
                            itemCount: filteredOrders.length,
                            itemBuilder: (context, index) =>
                                _buildKitchenTicket(filteredOrders[index]),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, Color color) {
    final selected = _statusFilter == key;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color,
      backgroundColor: AppTheme.surfaceWhite,
      side: BorderSide(color: selected ? color : color.withOpacity(0.3)),
      labelStyle: TextStyle(
        color: selected ? Colors.white : color,
        fontWeight: FontWeight.bold,
        fontSize: 12.5,
      ),
      onSelected: (_) => setState(() => _statusFilter = key),
    );
  }

  Widget _buildKitchenTicket(OrderModel order) {
    final statusColor = _getStatusColor(order.status);
    final elapsedMin = DateTime.now().difference(order.createdAt.toLocal()).inMinutes;
    final isLate = elapsedMin >= 15 && order.status != 'ready';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withOpacity(0.65), width: 1.8),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ticket Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.10),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: statusColor,
                      child: Text(
                        'T${order.tableNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Table ${order.tableNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.textDark,
                          ),
                        ),
                        Text(
                          order.customerName,
                          style: const TextStyle(fontSize: 11.5, color: AppTheme.lightBrown),
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        order.status.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 12,
                          color: isLate ? AppTheme.errorRed : AppTheme.lightBrown,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _formatElapsed(order.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isLate ? FontWeight.bold : FontWeight.w500,
                            color: isLate ? AppTheme.errorRed : AppTheme.lightBrown,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Items List
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                ...order.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryBrown.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${item.quantity}x',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: AppTheme.primaryBrown,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              if (item.customizationSummary.isNotEmpty)
                                Text(
                                  item.customizationSummary,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.lightBrown,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (order.orderNote != null && order.orderNote!.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.withOpacity(0.35)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined,
                            size: 14, color: Colors.deepOrange),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            order.orderNote!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Action Button
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final next = order.status == 'pending'
                      ? 'cooking'
                      : (order.status == 'cooking' ? 'ready' : 'delivered');
                  _orderService.updateOrderStatus(order.id, next);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: order.status == 'pending'
                      ? Colors.blue.shade700
                      : (order.status == 'cooking'
                          ? Colors.purple.shade700
                          : Colors.green.shade700),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: Icon(
                  order.status == 'pending'
                      ? Icons.local_fire_department_rounded
                      : (order.status == 'cooking'
                          ? Icons.check_circle_outline
                          : Icons.delivery_dining_rounded),
                  size: 18,
                ),
                label: Text(
                  order.status == 'pending'
                      ? 'Start Cooking'
                      : (order.status == 'cooking' ? 'Mark Ready' : 'Mark Delivered'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
