import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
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
  }

  String _getBaseUrl() {
    if (kIsWeb) {
      try {
        return Uri.base.origin;
      } catch (e) {
        return 'https://coffeshop-b6ace.web.app';
      }
    }
    return 'https://coffeshop-b6ace.web.app';
  }

  Future<pw.Document> _buildTableQrPdf(TableModel table) async {
    final doc = pw.Document();
    final baseUrl = _getBaseUrl();
    final qrData = '$baseUrl/#/order/${table.id}';
    final shopName = await ShopSettingsService.getShopName();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(20),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFF4A3B32), width: 3),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(16)),
            ),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  shopName.toUpperCase(),
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF4A3B32),
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  'WELCOME',
                  style: pw.TextStyle(
                    fontSize: 10,
                    letterSpacing: 2,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFFD4AF37),
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFF4A3B32),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
                  ),
                  child: pw.Text(
                    table.name,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'Order for Scan',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF4A3B32),
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrData,
                  width: 150,
                  height: 150,
                ),
                pw.SizedBox(height: 12),
                pw.Text(
                  'Scan with your phone camera',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF4A3B32),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Browse menu & order directly from your table',
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey700,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
    return doc;
  }

  Future<void> _printTableQr(TableModel table) async {
    final doc = await _buildTableQrPdf(table);
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  Future<void> _downloadTableQr(TableModel table) async {
    final doc = await _buildTableQrPdf(table);
    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: 'Table_${table.tableNumber}_QR.pdf');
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
        content: SingleChildScrollView(
          child: Column(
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
                try {
                  await _tableService.addTable(num, name);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to add table: $e')),
                    );
                  }
                }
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
    String qrData = '$baseUrl/#/order/${table.id}';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('QR Code for ${table.name}'),
        content: SingleChildScrollView(
          child: Column(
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      context.go('/order/${table.id}');
                    },
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Open View'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _downloadTableQr(table),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBrown,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('Download QR'),
                  ),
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
          content: SingleChildScrollView(
            child: Column(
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
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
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
                        : ListView.builder(
                            itemCount: tables.length,
                            itemBuilder: (context, index) {
                              final table = tables[index];
                              bool isOccupied = table.status == 'occupied';

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: isOccupied ? Colors.red : Colors.green,
                                    width: 1.5,
                                  ),
                                ),
                                color: isOccupied
                                    ? Colors.red.withOpacity(0.05)
                                    : Colors.green.withOpacity(0.05),
                                child: InkWell(
                                  onTap: () => _showStatusDialog(table),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.table_restaurant,
                                          size: 36,
                                          color: isOccupied ? Colors.red : Colors.green,
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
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
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: isOccupied ? Colors.red[700] : Colors.green[700],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () => _showQrDialog(table),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.primaryBrown,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          ),
                                          icon: const Icon(Icons.qr_code, size: 16),
                                          label: const Text('QR Code', style: TextStyle(fontSize: 12)),
                                        ),
                                      ],
                                    ),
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
