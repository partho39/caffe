import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/config/subscription_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/category_model.dart';
import '../../models/menu_item_model.dart';
import '../../services/auth/auth_service.dart';
import '../../services/billing/billing_service.dart';
import '../../services/image_upload_service.dart';
import '../../services/menu/menu_service.dart';
import '../../services/utils/image_processor.dart';
import '../../shared/widgets/cached_image_widget.dart';
import '../../shared/widgets/pro_feature_gate.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final MenuService _menuService = MenuService();
  final ImageUploadService _imageUploadService = ImageUploadService();
  final ImagePicker _imagePicker = ImagePicker();
  final Uuid _uuid = const Uuid();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedCategoryFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMenuItemDialog({MenuItemModel? item, required List<CategoryModel> categories}) {
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('প্রথমে কমপক্ষে একটি ক্যাটাগরি যোগ করুন!')),
      );
      return;
    }

    final nameController = TextEditingController(text: item?.name ?? '');
    final descController = TextEditingController(text: item?.description ?? '');
    final priceController = TextEditingController(
      text: item != null ? item.price.toStringAsFixed(0) : '',
    );
    final imageUrlController = TextEditingController(text: item?.imageUrl ?? '');

    String selectedCategoryId = categories.any((c) => c.id == item?.categoryId)
        ? item!.categoryId
        : categories.first.id;
    bool isAvailable = item?.isAvailable ?? true;
    String imageKey = item?.imageKey ?? '';
    String? newlyUploadedKey;
    bool isUploading = false;
    bool isSaving = false;

    VoidCallback? dialogStateUpdater;
    imageUrlController.addListener(() {
      dialogStateUpdater?.call();
    });

    Future<void> pickAndUploadImage(StateSetter setDialogState) async {
      try {
        XFile? pickedFile;
        if (kIsWeb) {
          pickedFile = await _imagePicker.pickImage(source: ImageSource.gallery);
        } else {
          final source = await showModalBottomSheet<ImageSource>(
            context: context,
            builder: (context) => SafeArea(
              child: Wrap(
                children: [
                  ListTile(
                    leading: const Icon(Icons.camera_alt, color: AppTheme.primaryBrown),
                    title: const Text('Camera'),
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_library, color: AppTheme.primaryBrown),
                    title: const Text('Gallery'),
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                ],
              ),
            ),
          );
          if (source == null) return;
          pickedFile = await _imagePicker.pickImage(source: source);
        }

        if (pickedFile == null) return;

        setDialogState(() => isUploading = true);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ছবি আপলোড হচ্ছে...')),
          );
        }

        final bytes = await pickedFile.readAsBytes();
        final optimizedBytes = await processAndOptimizeImage(bytes);
        final cafeId = AuthService().currentUser?.uid ?? 'default_shop';

        final result = await _imageUploadService.uploadMenuImage(optimizedBytes, cafeId);

        setDialogState(() {
          imageUrlController.text = result.url;
          imageKey = result.key;
          newlyUploadedKey = result.key;
          isUploading = false;
        });
      } catch (e) {
        setDialogState(() => isUploading = false);
        String errorMsg = 'আপলোড ব্যর্থ হয়েছে';
        if (e is TooLargeException || e.toString().contains('বড়')) {
          errorMsg = 'ছবি অনেক বড়';
        } else if (e is NetworkException || e.toString().contains('ইন্টারনেট')) {
          errorMsg = 'ইন্টারনেট সংযোগ পরীক্ষা করুন';
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: AppTheme.errorRed,
              action: SnackBarAction(
                label: 'পুনরায় চেষ্টা করুন',
                textColor: Colors.white,
                onPressed: () => pickAndUploadImage(setDialogState),
              ),
            ),
          );
        }
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          dialogStateUpdater = () => setDialogState(() {});
          final busy = isUploading || isSaving;

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Styled Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                    decoration: const BoxDecoration(
                      color: AppTheme.primaryBrown,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item == null ? Icons.add_circle_outline : Icons.edit_note,
                          color: AppTheme.accentGold,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item == null ? 'নতুন খাবার যুক্ত করুন' : 'মেনু আইটেম আপডেট করুন',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: busy ? null : () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),

                  // Body
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Section 1: Photo Picker Card
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundCream,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.lightBrown.withOpacity(0.2)),
                            ),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: busy ? null : () => pickAndUploadImage(setDialogState),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SizedBox(
                                        width: 84,
                                        height: 84,
                                        child: CachedImageWidget(
                                          imageUrl: imageUrlController.text.trim(),
                                          width: 84,
                                          height: 84,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                      ),
                                      if (isUploading)
                                        Container(
                                          width: 84,
                                          height: 84,
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.45),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'খাবারের ছবি',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: AppTheme.textDark,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          ElevatedButton.icon(
                                            onPressed: busy
                                                ? null
                                                : () => pickAndUploadImage(setDialogState),
                                            icon: const Icon(Icons.upload, size: 15),
                                            label: const Text('Upload', style: TextStyle(fontSize: 12)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppTheme.primaryBrown,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 12, vertical: 8),
                                              minimumSize: const Size(0, 32),
                                            ),
                                          ),
                                          if (imageUrlController.text.trim().isNotEmpty)
                                            TextButton.icon(
                                              onPressed: busy
                                                  ? null
                                                  : () {
                                                      setDialogState(() {
                                                        imageUrlController.text = '';
                                                        imageKey = '';
                                                      });
                                                    },
                                              icon: const Icon(Icons.delete_outline,
                                                  size: 15, color: AppTheme.errorRed),
                                              label: const Text(
                                                'Remove',
                                                style: TextStyle(
                                                    fontSize: 12, color: AppTheme.errorRed),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: imageUrlController,
                            enabled: !busy,
                            decoration: InputDecoration(
                              labelText: 'Image URL (Optional)',
                              hintText: 'https://...',
                              prefixIcon: const Icon(Icons.link, size: 19),
                              errorText: CachedImageWidget.validateImageUrl(
                                  imageUrlController.text.trim()),
                              errorMaxLines: 2,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Section 2: Basic Details
                          TextField(
                            controller: nameController,
                            enabled: !busy,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Item Name *',
                              hintText: 'যেমন: Cappuccino, Chicken Burger',
                              prefixIcon: Icon(Icons.fastfood_outlined, size: 19),
                            ),
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<String>(
                                  value: selectedCategoryId,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Category *',
                                    prefixIcon: Icon(Icons.category_outlined, size: 19),
                                  ),
                                  items: categories.map((cat) {
                                    return DropdownMenuItem(
                                      value: cat.id,
                                      child: Text(cat.name, overflow: TextOverflow.ellipsis),
                                    );
                                  }).toList(),
                                  onChanged: busy
                                      ? null
                                      : (val) {
                                          if (val != null) {
                                            setDialogState(() => selectedCategoryId = val);
                                          }
                                        },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: priceController,
                                  enabled: !busy,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Price (৳) *',
                                    prefixIcon: Icon(Icons.payments_outlined, size: 18),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: descController,
                            enabled: !busy,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Description (Optional)',
                              hintText: 'সংক্ষিপ্ত বিবরণ লিখুন...',
                              prefixIcon: Icon(Icons.notes_outlined, size: 19),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Availability Card
                          Container(
                            decoration: BoxDecoration(
                              color: isAvailable
                                  ? Colors.green.withOpacity(0.08)
                                  : Colors.grey.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isAvailable
                                    ? Colors.green.withOpacity(0.35)
                                    : Colors.grey.withOpacity(0.3),
                              ),
                            ),
                            child: SwitchListTile(
                              title: const Text(
                                'Available for Order',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                              subtitle: Text(
                                isAvailable
                                    ? 'কাস্টমার মেনুতে এটি দেখতে ও অর্ডার করতে পারবে'
                                    : 'মেনুতে Out of Stock হিসেবে থাকবে',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              value: isAvailable,
                              activeColor: AppTheme.primaryBrown,
                              onChanged: busy
                                  ? null
                                  : (val) => setDialogState(() => isAvailable = val),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Footer Actions
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundCream,
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                      border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.15))),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: busy ? null : () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final name = nameController.text.trim();
                                  final parsedPrice = double.tryParse(priceController.text.trim());
                                  if (name.isEmpty) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      const SnackBar(
                                        content: Text('খাবারের নাম লিখুন!'),
                                        backgroundColor: AppTheme.errorRed,
                                      ),
                                    );
                                    return;
                                  }
                                  if (parsedPrice == null || parsedPrice <= 0) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      const SnackBar(
                                        content: Text('সঠিক দাম (৳) লিখুন!'),
                                        backgroundColor: AppTheme.errorRed,
                                      ),
                                    );
                                    return;
                                  }

                                  final trimmedImageUrl = imageUrlController.text.trim();
                                  final imageUrlError =
                                      CachedImageWidget.validateImageUrl(trimmedImageUrl);
                                  if (imageUrlError != null) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      SnackBar(
                                        content: Text(imageUrlError),
                                        backgroundColor: AppTheme.errorRed,
                                      ),
                                    );
                                    return;
                                  }

                                  setDialogState(() => isSaving = true);
                                  try {
                                    final oldImageKey = item?.imageKey ?? '';
                                    final newItem = MenuItemModel(
                                      id: item?.id ?? _uuid.v4(),
                                      categoryId: selectedCategoryId,
                                      name: name,
                                      description: descController.text.trim(),
                                      price: parsedPrice,
                                      imageUrl: trimmedImageUrl,
                                      imageKey: imageKey,
                                      isAvailable: isAvailable,
                                    );
                                    await _menuService.saveMenuItem(newItem);

                                    if (oldImageKey.isNotEmpty &&
                                        oldImageKey.startsWith('menu/') &&
                                        oldImageKey != imageKey) {
                                      _imageUploadService.deleteImage(oldImageKey);
                                    }

                                    newlyUploadedKey = null;
                                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context).showSnackBar(
                                        SnackBar(
                                          content: Text(item == null
                                              ? '$name মেনুতে যুক্ত হয়েছে!'
                                              : '$name আপডেট হয়েছে!'),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (dialogContext.mounted) {
                                      setDialogState(() => isSaving = false);
                                    }
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context).showSnackBar(
                                        SnackBar(
                                          content: Text('Save ব্যর্থ হয়েছে: $e'),
                                          backgroundColor: AppTheme.errorRed,
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline, size: 18),
                          label: Text(item == null ? 'Add Item' : 'Save Changes'),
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
    ).then((_) {
      if (newlyUploadedKey != null && newlyUploadedKey != item?.imageKey) {
        _imageUploadService.deleteImage(newlyUploadedKey!);
      }
      nameController.dispose();
      descController.dispose();
      priceController.dispose();
      imageUrlController.dispose();
    });
  }

  void _confirmDeleteItem(MenuItemModel item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: Text('আপনি কি নিশ্চিত যে "${item.name}" মেনু থেকে ডিলিট করতে চান?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () async {
              await _menuService.deleteMenuItem(item.id);
              if (item.imageKey.isNotEmpty && item.imageKey.startsWith('menu/')) {
                _imageUploadService.deleteImage(item.imageKey);
              }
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
    return StreamBuilder<List<CategoryModel>>(
      stream: _menuService.getCategories(),
      builder: (context, categorySnapshot) {
        final categories = categorySnapshot.data ?? [];

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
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
                        'Manage Menu Items',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        'ক্যাটাগরি অনুযায়ী খাবার সাজিয়ে রাখুন',
                        style: TextStyle(fontSize: 12, color: AppTheme.lightBrown),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (!BillingService().isProActive) {
                        final items = await _menuService.getMenuItems().first;
                        if (!context.mounted) return;
                        if (items.length >= SubscriptionConfig.freeMenuItemLimit) {
                          await ProFeatureGate.showUpgradeDialog(
                            context,
                            title: 'মেনু আইটেম সীমা পূর্ণ',
                            message:
                                'ফ্রি প্ল্যানে সর্বোচ্চ ${SubscriptionConfig.freeMenuItemLimit}টি মেনু আইটেম যোগ করা যায়। আনলিমিটেড আইটেম যোগ করতে প্রো প্ল্যান নিন।',
                          );
                          return;
                        }
                      }
                      if (context.mounted) {
                        _showMenuItemDialog(categories: categories);
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add Menu Item'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search Bar
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'খাবারের নাম দিয়ে খুঁজুন...',
                  hintStyle: const TextStyle(fontSize: 13, color: AppTheme.lightBrown),
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.lightBrown),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              if (categories.isNotEmpty)
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: const Text('All'),
                          selected: _selectedCategoryFilter == 'all',
                          selectedColor: AppTheme.primaryBrown,
                          labelStyle: TextStyle(
                            color: _selectedCategoryFilter == 'all'
                                ? Colors.white
                                : AppTheme.primaryBrown,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => setState(() => _selectedCategoryFilter = 'all'),
                        ),
                      ),
                      ...categories.map((cat) {
                        final selected = _selectedCategoryFilter == cat.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(cat.name),
                            selected: selected,
                            selectedColor: AppTheme.primaryBrown,
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : AppTheme.primaryBrown,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            onSelected: (_) => setState(() => _selectedCategoryFilter = cat.id),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              const SizedBox(height: 12),

              // Menu Items List
              Expanded(
                child: StreamBuilder<List<MenuItemModel>>(
                  stream: _menuService.getMenuItems(),
                  builder: (context, menuSnapshot) {
                    if (menuSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final allItems = menuSnapshot.data ?? [];
                    if (allItems.isEmpty) {
                      return const Center(
                        child: Text('No menu items found. Add one!'),
                      );
                    }

                    final filteredItems = allItems.where((item) {
                      final matchesCat = _selectedCategoryFilter == 'all' ||
                          item.categoryId == _selectedCategoryFilter;
                      final matchesSearch = _searchQuery.isEmpty ||
                          item.name.toLowerCase().contains(_searchQuery) ||
                          item.description.toLowerCase().contains(_searchQuery);
                      return matchesCat && matchesSearch;
                    }).toList();

                    if (filteredItems.isEmpty) {
                      return const Center(
                        child: Text(
                          'এই ফিল্টারে কোনো খাবার পাওয়া যায়নি।',
                          style: TextStyle(color: AppTheme.lightBrown),
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: filteredItems.length,
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];
                        final category = categories.firstWhere(
                          (cat) => cat.id == item.categoryId,
                          orElse: () =>
                              CategoryModel(id: '', name: 'Uncategorized', description: ''),
                        );

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: item.isAvailable
                                  ? Colors.grey.withOpacity(0.15)
                                  : Colors.red.withOpacity(0.25),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  SizedBox(
                                    width: 66,
                                    height: 66,
                                    child: CachedImageWidget(
                                      imageUrl: item.imageUrl,
                                      width: 66,
                                      height: 66,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  if (!item.isAvailable)
                                    Container(
                                      width: 66,
                                      height: 66,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.55),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'OFF',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15.5,
                                        color: AppTheme.textDark,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppTheme.accentGold.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            category.name,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryBrown,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '৳${item.price.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: AppTheme.primaryBrown,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.description.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        item.description,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.lightBrown,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 20, color: AppTheme.primaryBrown),
                                    onPressed: () => _showMenuItemDialog(
                                      item: item,
                                      categories: categories,
                                    ),
                                    tooltip: 'Edit',
                                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                    padding: EdgeInsets.zero,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20, color: AppTheme.errorRed),
                                    onPressed: () => _confirmDeleteItem(item),
                                    tooltip: 'Delete',
                                    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                    padding: EdgeInsets.zero,
                                  ),
                                  Switch(
                                    value: item.isAvailable,
                                    activeColor: AppTheme.primaryBrown,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (val) {
                                      _menuService.saveMenuItem(
                                        MenuItemModel(
                                          id: item.id,
                                          categoryId: item.categoryId,
                                          name: item.name,
                                          description: item.description,
                                          price: item.price,
                                          imageUrl: item.imageUrl,
                                          imageKey: item.imageKey,
                                          isAvailable: val,
                                        ),
                                      );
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
            ],
          ),
        );
      },
    );
  }
}
