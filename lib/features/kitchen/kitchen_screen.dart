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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kitchen Display System (KDS)',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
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
                  return const Center(child: Text('No active kitchen orders.'));
                }

                // Filter orders that are pending, cooking, or ready
                final kitchenOrders = snapshot.data!
                    .where((o) =>
                        o.status == 'pending' ||
                        o.status == 'cooking' ||
                        o.status == 'ready')
                    .toList();

                int currentPendingCount = kitchenOrders.where((o) => o.status == 'pending').length;
                if (currentPendingCount > _lastPendingCount) {
                  SoundService.playNotificationSound();
                }
                _lastPendingCount = currentPendingCount;

                if (kitchenOrders.isEmpty) {
                  return const Center(
                    child: Text('All orders completed! Kitchen is clear ☕'),
                  );
                }

                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 360,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.1,
                  ),
                  itemCount: kitchenOrders.length,
                  itemBuilder: (context, index) {
                    final order = kitchenOrders[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _getKitchenBorderColor(order.status),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Table ${order.tableNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: AppTheme.primaryBrown,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _getKitchenBorderColor(order.status)
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  order.status.toUpperCase(),
                                  style: TextStyle(
                                    color: _getKitchenBorderColor(order.status),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Customer: ${order.customerName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const Divider(height: 16),
                          Expanded(
                            child: ListView(
                              children: order.items
                                  .map((item) => Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Text(
                                          '• ${item.name} (x${item.quantity})',
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (order.status == 'pending')
                                ElevatedButton(
                                  onPressed: () => _orderService
                                      .updateOrderStatus(order.id, 'cooking'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                  ),
                                  child: const Text('Start Cooking',
                                      style: TextStyle(fontSize: 12)),
                                ),
                              if (order.status == 'cooking')
                                ElevatedButton(
                                  onPressed: () => _orderService
                                      .updateOrderStatus(order.id, 'ready'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                  ),
                                  child: const Text('Mark Ready',
                                      style: TextStyle(fontSize: 12)),
                                ),
                              if (order.status == 'ready')
                                ElevatedButton(
                                  onPressed: () => _orderService
                                      .updateOrderStatus(order.id, 'delivered'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                  ),
                                  child: const Text('Mark Delivered',
                                      style: TextStyle(fontSize: 12)),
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
        ],
      ),
    );
  }

  Color _getKitchenBorderColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'cooking':
        return Colors.blue;
      case 'ready':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }
}
