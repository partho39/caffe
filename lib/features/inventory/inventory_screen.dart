import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../models/inventory_model.dart';
import '../../services/inventory/inventory_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final InventoryService _inventoryService = InventoryService();
  final Uuid _uuid = const Uuid();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  bool _onlyLowStock = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _adjustQuantity(InventoryItemModel item, double delta) async {
    final newQty = (item.quantity + delta).clamp(0.0, 999999.0);
    await _inventoryService.saveInventoryItem(
      InventoryItemModel(
        id: item.id,
        shopId: item.shopId,
        itemName: item.itemName,
        quantity: newQty,
        unit: item.unit,
        minStockAlert: item.minStockAlert,
      ),
    );
  }

  void _showItemDialog({InventoryItemModel? item}) {
    final nameController = TextEditingController(text: item?.itemName ?? '');
    final qtyController = TextEditingController(
      text: item != null ? item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 1) : '',
    );
    final unitController = TextEditingController(text: item?.unit ?? 'kg');
    final alertController = TextEditingController(
      text: item != null
          ? item.minStockAlert.toStringAsFixed(item.minStockAlert % 1 == 0 ? 0 : 1)
          : '5',
    );
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryBrown,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.inventory_2_outlined,
                          color: AppTheme.accentGold, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item == null ? 'নতুন স্টক আইটেম' : 'স্টক আইটেম আপডেট',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        enabled: !isSaving,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Item Name *',
                          hintText: 'যেমন: Coffee Beans, Milk, Sugar',
                          prefixIcon: Icon(Icons.label_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: qtyController,
                              enabled: !isSaving,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Quantity *',
                                prefixIcon: Icon(Icons.numbers),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: unitController,
                              enabled: !isSaving,
                              decoration: const InputDecoration(
                                labelText: 'Unit *',
                                hintText: 'kg, L, pcs',
                                prefixIcon: Icon(Icons.scale_outlined),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: alertController,
                        enabled: !isSaving,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Low Stock Alert Level',
                          prefixIcon: Icon(Icons.warning_amber_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: isSaving
                            ? null
                            : () async {
                                final name = nameController.text.trim();
                                final qty = double.tryParse(qtyController.text.trim());
                                if (name.isEmpty || qty == null) {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('সঠিক নাম ও পরিমাণ দিন!'),
                                      backgroundColor: AppTheme.errorRed,
                                    ),
                                  );
                                  return;
                                }
                                setDialogState(() => isSaving = true);
                                try {
                                  final newItem = InventoryItemModel(
                                    id: item?.id ?? _uuid.v4(),
                                    itemName: name,
                                    quantity: qty,
                                    unit: unitController.text.trim().isEmpty
                                        ? 'pcs'
                                        : unitController.text.trim(),
                                    minStockAlert:
                                        double.tryParse(alertController.text.trim()) ?? 5.0,
                                  );
                                  await _inventoryService.saveInventoryItem(newItem);
                                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                                } catch (e) {
                                  if (dialogContext.mounted) {
                                    setDialogState(() => isSaving = false);
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Save'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(InventoryItemModel item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Item'),
        content: Text('আপনি কি "${item.itemName}" ইনভেন্টরি থেকে ডিলিট করতে চান?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () async {
              await _inventoryService.deleteInventoryItem(item.id);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StreamBuilder<List<InventoryItemModel>>(
        stream: _inventoryService.getInventoryItems(),
        builder: (context, snapshot) {
          final allItems = snapshot.data ?? [];
          final lowStockCount =
              allItems.where((i) => i.quantity <= i.minStockAlert).length;

          final filtered = allItems.where((i) {
            final matchesSearch = _searchQuery.isEmpty ||
                i.itemName.toLowerCase().contains(_searchQuery);
            final matchesFilter = !_onlyLowStock || i.quantity <= i.minStockAlert;
            return matchesSearch && matchesFilter;
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Inventory & Stock',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        'র-ম্যাটেরিয়াল ও স্টক এলার্ট ম্যানেজমেন্ট',
                        style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showItemDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Stock Item'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Summary Strip
              Row(
                children: [
                  Expanded(
                    child: _SummaryMiniCard(
                      label: 'Total Items',
                      value: '${allItems.length}',
                      icon: Icons.inventory_2_outlined,
                      color: AppTheme.primaryBrown,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: 'Low Stock Alert',
                      value: '$lowStockCount',
                      icon: Icons.warning_amber_rounded,
                      color: lowStockCount > 0 ? AppTheme.errorRed : Colors.green.shade700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Search & Filter Row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) =>
                          setState(() => _searchQuery = v.trim().toLowerCase()),
                      decoration: InputDecoration(
                        hintText: 'স্টক আইটেম খুঁজুন...',
                        hintStyle:
                            const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
                        prefixIcon:
                            const Icon(Icons.search, size: 19, color: AppTheme.lightBrown),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text('Low Stock ($lowStockCount)'),
                    selected: _onlyLowStock,
                    selectedColor: AppTheme.errorRed.withOpacity(0.15),
                    checkmarkColor: AppTheme.errorRed,
                    labelStyle: TextStyle(
                      color: _onlyLowStock ? AppTheme.errorRed : AppTheme.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (v) => setState(() => _onlyLowStock = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // List
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'কোনো ইনভেন্টরি আইটেম পাওয়া যায়নি।',
                              style: TextStyle(color: AppTheme.lightBrown),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              final isLow = item.quantity <= item.minStockAlert;
                              final maxRef = (item.minStockAlert * 3).clamp(1.0, 999999.0);
                              final progress = (item.quantity / maxRef).clamp(0.0, 1.0);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isLow
                                        ? AppTheme.errorRed.withOpacity(0.55)
                                        : Colors.grey.withOpacity(0.15),
                                    width: isLow ? 1.4 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 19,
                                          backgroundColor: isLow
                                              ? AppTheme.errorRed.withOpacity(0.12)
                                              : AppTheme.accentGold.withOpacity(0.25),
                                          child: Icon(
                                            isLow
                                                ? Icons.warning_amber_rounded
                                                : Icons.inventory_2_outlined,
                                            color: isLow
                                                ? AppTheme.errorRed
                                                : AppTheme.primaryBrown,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      item.itemName,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 15.5,
                                                        color: AppTheme.textDark,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isLow) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(
                                                          horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme.errorRed
                                                            .withOpacity(0.12),
                                                        borderRadius:
                                                            BorderRadius.circular(6),
                                                      ),
                                                      child: const Text(
                                                        'LOW STOCK',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.errorRed,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Stock: ${item.quantity.toStringAsFixed(item.quantity % 1 == 0 ? 0 : 1)} ${item.unit}  •  Alert at: ${item.minStockAlert.toStringAsFixed(0)} ${item.unit}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: isLow
                                                      ? AppTheme.errorRed
                                                      : AppTheme.lightBrown,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                  size: 20,
                                                  color: AppTheme.primaryBrown),
                                              onPressed: () => _adjustQuantity(item, -1),
                                              tooltip: '-1',
                                              constraints: const BoxConstraints(
                                                  minWidth: 32, minHeight: 32),
                                              padding: EdgeInsets.zero,
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.add_circle_outline,
                                                  size: 20,
                                                  color: AppTheme.primaryBrown),
                                              onPressed: () => _adjustQuantity(item, 1),
                                              tooltip: '+1',
                                              constraints: const BoxConstraints(
                                                  minWidth: 32, minHeight: 32),
                                              padding: EdgeInsets.zero,
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined,
                                                  size: 19, color: AppTheme.lightBrown),
                                              onPressed: () => _showItemDialog(item: item),
                                              constraints: const BoxConstraints(
                                                  minWidth: 32, minHeight: 32),
                                              padding: EdgeInsets.zero,
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline,
                                                  size: 19, color: AppTheme.errorRed),
                                              onPressed: () => _confirmDelete(item),
                                              constraints: const BoxConstraints(
                                                  minWidth: 32, minHeight: 32),
                                              padding: EdgeInsets.zero,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: progress,
                                        minHeight: 5,
                                        backgroundColor:
                                            AppTheme.primaryBrown.withOpacity(0.08),
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          isLow ? AppTheme.errorRed : Colors.green.shade600,
                                        ),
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
      ),
    );
  }
}

class _SummaryMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryMiniCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.lightBrown)),
              Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
