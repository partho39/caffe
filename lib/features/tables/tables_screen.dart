import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_theme.dart';
import '../../models/table_model.dart';
import '../../services/table/table_service.dart';
import '../../services/settings/shop_settings_service.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  final TableService _tableService = TableService();

  @override
  void initState() {
    super.initState();
    _tableService.initializeDefaultTables();
  }

  String _getBaseUrl() {
    if (kIsWeb) {
      try {
        return html.window.location.origin;
      } catch (e) {
        return 'https://coffeshop-b6ace.web.app';
      }
    }
    return 'https://coffeshop-b6ace.web.app';
  }

  Future<void> _printTableQr(TableModel table) async {
    final doc = pw.Document();
    final baseUrl = _getBaseUrl();
    final qrData = '$baseUrl/#/order/${table.tableNumber}';
    final shopName = await ShopSettingsService.getShopName();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        build: (pw.Context context) {
          return pw.Center(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(
                  shopName,
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 20),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 1.5),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  ),
                  child: pw.Text(
                    table.name,
                    style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 24),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrData,
                  width: 170,
                  height: 170,
                ),
                pw.SizedBox(height: 24),
                pw.Text(
                  'Scan with your phone camera to order',
                  style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey800),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  void _showAddTableDialog(List<TableModel> existingTables) {
    int nextNumber = existingTables.isEmpty
        ? 1
        : (existingTables.map((t) => t.tableNumber).reduce((a, b) => a > b ? a : b) + 1);
    final nameController = TextEditingController(text: 'Table $nextNumber');
    final numberController = TextEditingController(text: nextNumber.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Table'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numberController,
              decoration: const InputDecoration(labelText: 'Table Number'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Table Name (e.g. VIP Table 1)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              int num = int.tryParse(numberController.text) ?? nextNumber;
              String name = nameController.text.trim();
              if (name.isNotEmpty) {
                await _tableService.addTable(num, name);
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Add Table'),
          ),
        ],
      ),
    );
  }

  void _showQrDialog(TableModel table) {
    String baseUrl = _getBaseUrl();
    String qrData = '$baseUrl/#/order/${table.tableNumber}';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('QR Code for ${table.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SizedBox(
                width: 200,
                height: 200,
                child: QrImageView(
                  data: qrData,
                  version: QrVersions.auto,
                  gapless: true,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Scan with phone camera to order',
              style: const TextStyle(color: AppTheme.lightBrown, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    context.go('/order/${table.tableNumber}');
                  },
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open View'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => _printTableQr(table),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGold,
                    foregroundColor: AppTheme.primaryBrown,
                  ),
                  icon: const Icon(Icons.print, size: 16),
                  label: const Text('Print QR Card'),
                ),
              ],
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

  void _showStatusDialog(TableModel table) {
    final nameController = TextEditingController(text: table.currentCustomerName ?? '');
    String selectedStatus = table.status;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Manage ${table.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedStatus,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'available', child: Text('Available')),
                  DropdownMenuItem(value: 'occupied', child: Text('Occupied')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() {
                      selectedStatus = val;
                    });
                  }
                },
              ),
              const SizedBox(height: 16),
              if (selectedStatus == 'occupied')
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Customer Name'),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await _tableService.deleteTable(table.id);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Delete Table', style: TextStyle(color: Colors.red)),
            ),
            if (table.status == 'occupied')
              TextButton(
                onPressed: () async {
                  await _tableService.releaseTable(table.id);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Release', style: TextStyle(color: Colors.orange)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await _tableService.updateTableStatus(
                  table.id,
                  selectedStatus,
                  customerName: selectedStatus == 'occupied' ? nameController.text.trim() : null,
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: StreamBuilder<List<TableModel>>(
        stream: _tableService.getTables(),
        builder: (context, snapshot) {
          final tables = snapshot.data ?? [];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Table Management (${tables.length} Tables)',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showAddTableDialog(tables),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Table'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : tables.isEmpty
                        ? const Center(child: Text('No tables found. Add a table to begin!'))
                        : GridView.builder(
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: 1.1,
                            ),
                            itemCount: tables.length,
                            itemBuilder: (context, index) {
                              final table = tables[index];
                              bool isOccupied = table.status == 'occupied';

                              return InkWell(
                                onTap: () => _showStatusDialog(table),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isOccupied
                                        .toString()
                                        .contains('true') // isOccupied
                                        ? Colors.red.withOpacity(0.1)
                                        : Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isOccupied ? Colors.red : Colors.green,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Card(
                                        elevation: 0,
                                        color: Colors.transparent,
                                        child: Icon(
                                          Icons.table_restaurant,
                                          size: 36,
                                          color: isOccupied ? Colors.red : Colors.green,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        table.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: AppTheme.textDark,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        isOccupied ? (table.currentCustomerName ?? 'Occupied') : 'Available',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isOccupied ? Colors.red[700] : Colors.green[700],
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const Spacer(),
                                      ElevatedButton.icon(
                                        onPressed: () => _showQrDialog(table),
                                        icon: const Icon(Icons.qr_code, size: 14),
                                        label: const Text('QR Code', style: TextStyle(fontSize: 12)),
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          minimumSize: const Size(0, 28),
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
      ),
    );
  }
}
