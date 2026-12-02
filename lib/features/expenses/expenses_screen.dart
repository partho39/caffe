import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../models/expense_model.dart';
import '../../services/expense/expense_service.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final ExpenseService _expenseService = ExpenseService();
  final Uuid _uuid = const Uuid();
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _categories = [
    'Ingredients',
    'Rent',
    'Utilities',
    'Staff',
    'Equipment',
    'Other',
  ];

  String _searchQuery = '';
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showExpenseDialog({ExpenseModel? expense}) {
    final titleController = TextEditingController(text: expense?.title ?? '');
    final amountController = TextEditingController(
      text: expense != null ? expense.amount.toStringAsFixed(0) : '',
    );
    String selectedCat = _categories.contains(expense?.category)
        ? expense!.category
        : _categories.first;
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
                      const Icon(Icons.account_balance_wallet_outlined,
                          color: AppTheme.accentGold, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          expense == null ? 'নতুন খরচ যুক্ত করুন' : 'খরচ আপডেট করুন',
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
                        controller: titleController,
                        enabled: !isSaving,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Expense Title *',
                          hintText: 'যেমন: Milk & Sugar, Electricity Bill',
                          prefixIcon: Icon(Icons.receipt_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: amountController,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Amount (৳) *',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: selectedCat,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: _categories
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (val) {
                                if (val != null) setDialogState(() => selectedCat = val);
                              },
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
                                final title = titleController.text.trim();
                                final amount = double.tryParse(amountController.text.trim());
                                if (title.isEmpty || amount == null || amount <= 0) {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('সঠিক বিবরণ ও পরিমাণ দিন!'),
                                      backgroundColor: AppTheme.errorRed,
                                    ),
                                  );
                                  return;
                                }
                                setDialogState(() => isSaving = true);
                                try {
                                  final newExpense = ExpenseModel(
                                    id: expense?.id ?? _uuid.v4(),
                                    title: title,
                                    amount: amount,
                                    category: selectedCat,
                                    date: expense?.date ?? DateTime.now(),
                                  );
                                  await _expenseService.saveExpense(newExpense);
                                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                                } catch (_) {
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

  void _confirmDelete(ExpenseModel expense) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Expense'),
        content: Text('আপনি কি "${expense.title}" ডিলিট করতে চান?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () async {
              await _expenseService.deleteExpense(expense.id);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Ingredients':
        return Icons.coffee_outlined;
      case 'Rent':
        return Icons.store_outlined;
      case 'Utilities':
        return Icons.bolt_outlined;
      case 'Staff':
        return Icons.people_outline;
      case 'Equipment':
        return Icons.kitchen_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StreamBuilder<List<ExpenseModel>>(
        stream: _expenseService.getExpenses(),
        builder: (context, snapshot) {
          final allExpenses = snapshot.data ?? [];
          final now = DateTime.now();

          double todayTotal = 0;
          double monthTotal = 0;
          double grandTotal = 0;

          for (final e in allExpenses) {
            final d = e.date.toLocal();
            grandTotal += e.amount;
            if (d.year == now.year && d.month == now.month) {
              monthTotal += e.amount;
              if (d.day == now.day) todayTotal += e.amount;
            }
          }

          final filtered = allExpenses.where((e) {
            final matchesCat =
                _selectedCategory == 'All' || e.category == _selectedCategory;
            final matchesSearch = _searchQuery.isEmpty ||
                e.title.toLowerCase().contains(_searchQuery) ||
                e.category.toLowerCase().contains(_searchQuery);
            return matchesCat && matchesSearch;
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
                        'Business Expenses',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        'দৈনিক ও মাসিক খরচের হিসাব',
                        style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showExpenseDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Expense'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Summary Strip
              Row(
                children: [
                  Expanded(
                    child: _ExpenseStatBox(
                      label: 'Today',
                      value: '৳${todayTotal.toStringAsFixed(0)}',
                      color: Colors.orange.shade800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ExpenseStatBox(
                      label: 'This Month',
                      value: '৳${monthTotal.toStringAsFixed(0)}',
                      color: AppTheme.primaryBrown,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ExpenseStatBox(
                      label: 'All Time',
                      value: '৳${grandTotal.toStringAsFixed(0)}',
                      color: AppTheme.errorRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Search
              TextField(
                controller: _searchController,
                onChanged: (v) =>
                    setState(() => _searchQuery = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'খরচের নাম বা ক্যাটাগরি দিয়ে খুঁজুন...',
                  hintStyle: const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
                  prefixIcon: const Icon(Icons.search, size: 19, color: AppTheme.lightBrown),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.lightBrown.withOpacity(0.25)),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Category Filter Chips
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: ['All', ..._categories].map((cat) {
                    final selected = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        selectedColor: AppTheme.primaryBrown,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppTheme.primaryBrown,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (_) => setState(() => _selectedCategory = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),

              // Expense List
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'কোনো খরচের রেকর্ড পাওয়া যায়নি।',
                              style: TextStyle(color: AppTheme.lightBrown),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final exp = filtered[index];
                              final dateStr =
                                  exp.date.toLocal().toString().split(' ')[0];

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.grey.withOpacity(0.15)),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 19,
                                      backgroundColor:
                                          AppTheme.errorRed.withOpacity(0.1),
                                      child: Icon(
                                        _getCategoryIcon(exp.category),
                                        color: AppTheme.errorRed,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            exp.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: AppTheme.textDark,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${exp.category}  •  $dateStr',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.lightBrown,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '৳${exp.amount.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15.5,
                                        color: AppTheme.errorRed,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 19, color: AppTheme.lightBrown),
                                      onPressed: () => _showExpenseDialog(expense: exp),
                                      constraints: const BoxConstraints(
                                          minWidth: 32, minHeight: 32),
                                      padding: EdgeInsets.zero,
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 19, color: AppTheme.errorRed),
                                      onPressed: () => _confirmDelete(exp),
                                      constraints: const BoxConstraints(
                                          minWidth: 32, minHeight: 32),
                                      padding: EdgeInsets.zero,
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

class _ExpenseStatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ExpenseStatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppTheme.lightBrown)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
