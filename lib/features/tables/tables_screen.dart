import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/config/subscription_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/table_model.dart';
import '../../services/billing/billing_service.dart';
import '../../services/settings/shop_settings_service.dart';
import '../../services/table/table_service.dart';
import '../../services/utils/pdf_font_helper.dart';
import '../../shared/widgets/pro_feature_gate.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  final TableService _tableService = TableService();
  String _statusFilter = 'all'; // 'all', 'available', 'occupied'
  String? _customQrBaseUrl;
  bool _isExportingBatch = false;

  @override
  void initState() {
    super.initState();
    _loadQrDomainSetting();
  }

  Future<void> _loadQrDomainSetting() async {
    final customUrl = await ShopSettingsService.getQrBaseUrl();
    if (!mounted) return;
    setState(() {
      _customQrBaseUrl = customUrl.isEmpty ? null : customUrl;
    });
  }

  String _tableQrUrl(TableModel table) =>
      AppConfig.buildTableOrderUrl(table.id, customBaseUrl: _customQrBaseUrl);

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── PDF & PNG QR Card Builders ────────────────────────────────────────────

  Future<pw.Widget> _buildPdfQrCard({
    required TableModel table,
    required String shopName,
    required pw.MemoryImage? shopImg,
    required double qrSize,
    required double titleSize,
    required double tableSize,
    required double padding,
  }) async {
    final qrData = _tableQrUrl(table);
    final tableImg = await PdfFontHelper.renderTextImageIfBengali(
      table.name,
      fontSize: tableSize,
      isBold: true,
      color: Colors.white,
      maxWidth: qrSize + 40,
      textAlign: TextAlign.center,
    );

    return pw.Container(
      padding: pw.EdgeInsets.all(padding),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: PdfColor.fromInt(0xFF4A3B32), width: 2.5),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(14)),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          PdfFontHelper.textWidget(
            shopName.toUpperCase(),
            preRendered: shopImg,
            fontSize: titleSize,
            isBold: true,
            color: PdfColor.fromInt(0xFF4A3B32),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'WELCOME',
            style: pw.TextStyle(
              fontSize: 9,
              letterSpacing: 2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFFD4AF37),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 7),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF4A3B32),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: PdfFontHelper.textWidget(
              table.name,
              preRendered: tableImg,
              fontSize: tableSize,
              isBold: true,
              color: PdfColors.white,
              textAlign: pw.TextAlign.center,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'SCAN TO ORDER',
            style: pw.TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF4A3B32),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: PdfColors.grey300, width: 1),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(
                errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
              ),
              data: qrData,
              width: qrSize,
              height: qrSize,
              drawText: false,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Scan with your phone camera',
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF4A3B32),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Browse menu & order directly from your table',
            style: const pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey700,
            ),
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<pw.Document> _buildSingleTableQrPdf(TableModel table) async {
    final doc = pw.Document();
    final shopName = await ShopSettingsService.getShopName();
    final theme = await PdfFontHelper.getBengaliTheme();
    final shopImg = await PdfFontHelper.renderTextImageIfBengali(
      shopName.toUpperCase(),
      fontSize: 18,
      isBold: true,
      color: const Color(0xFF4A3B32),
      maxWidth: 230,
      textAlign: TextAlign.center,
    );

    final card = await _buildPdfQrCard(
      table: table,
      shopName: shopName,
      shopImg: shopImg,
      qrSize: 145,
      titleSize: 18,
      tableSize: 18,
      padding: 18,
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        margin: const pw.EdgeInsets.all(18),
        build: (_) => pw.Theme(data: theme, child: card),
      ),
    );
    return doc;
  }

  Future<pw.Document> _buildAllTablesQrPdf(List<TableModel> tables) async {
    final doc = pw.Document();
    final shopName = await ShopSettingsService.getShopName();
    final theme = await PdfFontHelper.getBengaliTheme();
    final shopImg = await PdfFontHelper.renderTextImageIfBengali(
      shopName.toUpperCase(),
      fontSize: 14,
      isBold: true,
      color: const Color(0xFF4A3B32),
      maxWidth: 200,
      textAlign: TextAlign.center,
    );

    final cards = <pw.Widget>[];
    for (final table in tables) {
      cards.add(
        await _buildPdfQrCard(
          table: table,
          shopName: shopName,
          shopImg: shopImg,
          qrSize: 112,
          titleSize: 14,
          tableSize: 15,
          padding: 12,
        ),
      );
    }

    const int perPage = 4;
    for (int i = 0; i < cards.length; i += perPage) {
      final pageCards = cards.sublist(
        i,
        (i + perPage) > cards.length ? cards.length : (i + perPage),
      );
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(20),
          build: (_) {
            return pw.Theme(
              data: theme,
              child: pw.Column(
                children: [
                  for (int r = 0; r < 2; r++)
                    pw.Expanded(
                      child: pw.Row(
                        children: [
                          for (int c = 0; c < 2; c++)
                            pw.Expanded(
                              child: pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: (r * 2 + c) < pageCards.length
                                    ? pageCards[r * 2 + c]
                                    : pw.SizedBox(),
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
      );
    }
    return doc;
  }

  Future<void> _printTableQr(TableModel table) async {
    try {
      final doc = await _buildSingleTableQrPdf(table);
      await Printing.layoutPdf(
        name: 'Table_${table.tableNumber}_QR.pdf',
        onLayout: (PdfPageFormat format) async => doc.save(),
      );
    } catch (e) {
      _showSnack('QR প্রিন্ট করতে সমস্যা হয়েছে: $e', isError: true);
    }
  }

  Future<void> _downloadTableQrPdf(TableModel table) async {
    try {
      final doc = await _buildSingleTableQrPdf(table);
      final bytes = await doc.save();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Table_${table.tableNumber}_QR.pdf',
      );
    } catch (e) {
      _showSnack('PDF ডাউনলোড করতে সমস্যা হয়েছে: $e', isError: true);
    }
  }

  Future<void> _downloadTableQrPng(TableModel table) async {
    try {
      final doc = await _buildSingleTableQrPdf(table);
      final pdfBytes = await doc.save();
      await for (final page in Printing.raster(pdfBytes, pages: [0], dpi: 300)) {
        final pngBytes = await page.toPng();
        await Printing.sharePdf(
          bytes: pngBytes,
          filename: 'Table_${table.tableNumber}_QR.png',
        );
        break;
      }
    } catch (e) {
      _showSnack('PNG ডাউনলোড করতে সমস্যা হয়েছে: $e', isError: true);
    }
  }

  Future<void> _exportAllTableQrs(
    List<TableModel> tables, {
    required bool printDirect,
  }) async {
    if (tables.isEmpty || _isExportingBatch) return;
    setState(() => _isExportingBatch = true);
    try {
      final doc = await _buildAllTablesQrPdf(tables);
      if (printDirect) {
        await Printing.layoutPdf(
          name: 'All_Tables_QR_Cards.pdf',
          onLayout: (PdfPageFormat format) async => doc.save(),
        );
      } else {
        final bytes = await doc.save();
        await Printing.sharePdf(
          bytes: bytes,
          filename: 'All_Tables_QR_Cards.pdf',
        );
      }
    } catch (e) {
      _showSnack('সব QR এক্সপোর্ট করতে সমস্যা হয়েছে: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isExportingBatch = false);
    }
  }

  // ── Dialogs ────────────────────────────────────────────────────────────────

  void _showAddTableDialog(List<TableModel> existingTables) {
    final int nextNumber = existingTables.isEmpty
        ? 1
        : (existingTables.map((t) => t.tableNumber).reduce((a, b) => a > b ? a : b) + 1);
    final nameController = TextEditingController(text: 'Table $nextNumber');
    final numberController = TextEditingController(text: nextNumber.toString());
    String lastAutoName = 'Table $nextNumber';
    String? inlineError;
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add New Table'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: numberController,
                  enabled: !isSubmitting,
                  decoration: const InputDecoration(
                    labelText: 'Table Number *',
                    hintText: '1 - 1000',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (val) {
                    final parsed = int.tryParse(val.trim());
                    if (parsed != null && parsed >= 1) {
                      if (nameController.text.trim().isEmpty ||
                          nameController.text.trim() == lastAutoName) {
                        lastAutoName = 'Table $parsed';
                        nameController.text = lastAutoName;
                      }
                    }
                    if (inlineError != null) {
                      setDialogState(() => inlineError = null);
                    }
                  },
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  enabled: !isSubmitting,
                  decoration: const InputDecoration(
                    labelText: 'Table Name (e.g. VIP Table 1) *',
                  ),
                  onChanged: (_) {
                    if (inlineError != null) {
                      setDialogState(() => inlineError = null);
                    }
                  },
                ),
                if (inlineError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            inlineError!,
                            style: TextStyle(color: Colors.red.shade800, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final parsedNum = int.tryParse(numberController.text.trim());
                      final name = nameController.text.trim();

                      if (parsedNum == null || parsedNum < 1 || parsedNum > 1000) {
                        setDialogState(() {
                          inlineError = 'টেবিল নম্বর ১ থেকে ১০০০ এর মধ্যে দিন।';
                        });
                        return;
                      }
                      if (name.isEmpty) {
                        setDialogState(() {
                          inlineError = 'টেবিলের নাম লিখুন।';
                        });
                        return;
                      }
                      if (existingTables.any((t) => t.tableNumber == parsedNum)) {
                        setDialogState(() {
                          inlineError = 'Table $parsedNum ইতিমধ্যে যুক্ত আছে!';
                        });
                        return;
                      }

                      setDialogState(() {
                        isSubmitting = true;
                        inlineError = null;
                      });
                      try {
                        await _tableService.addTable(parsedNum, name);
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        _showSnack('$name ও QR কোড তৈরি হয়েছে!');
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            isSubmitting = false;
                            inlineError = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Add Table'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        nameController.dispose();
        numberController.dispose();
      });
    });
  }

  void _showBulkGenerateDialog(List<TableModel> existingTables) {
    final isPro = BillingService().isProActive;
    final remainingFree =
        SubscriptionConfig.freeTableLimit - existingTables.length;
    if (!isPro && remainingFree <= 0) {
      ProFeatureGate.showUpgradeDialog(
        context,
        title: 'টেবিল সীমা পূর্ণ',
        message:
            'ফ্রি প্ল্যানে সর্বোচ্চ ${SubscriptionConfig.freeTableLimit}টি টেবিল তৈরি করা যায়। একসাথে অনেক টেবিল জেনারেট করতে প্রো প্ল্যান নিন।',
      );
      return;
    }

    final int nextNumber = existingTables.isEmpty
        ? 1
        : (existingTables.map((t) => t.tableNumber).reduce((a, b) => a > b ? a : b) + 1);
    final existingNumbers = existingTables.map((t) => t.tableNumber).toSet();

    final startController = TextEditingController(text: nextNumber.toString());
    final countController = TextEditingController(
      text: isPro ? '5' : remainingFree.clamp(1, 5).toString(),
    );
    final prefixController = TextEditingController(text: 'Table');
    String? inlineError;
    bool isSubmitting = false;

    List<int> computeTargetNumbers() {
      final start = int.tryParse(startController.text.trim()) ?? 0;
      final count = int.tryParse(countController.text.trim()) ?? 0;
      if (start < 1 || count < 1) return const [];
      final cappedCount = isPro ? count.clamp(1, 50) : count.clamp(1, remainingFree);
      final targets = <int>[];
      int candidate = start;
      while (targets.length < cappedCount && candidate <= 1000) {
        if (!existingNumbers.contains(candidate)) {
          targets.add(candidate);
        }
        candidate++;
      }
      return targets;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final previewNumbers = computeTargetNumbers();
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.auto_awesome_motion, color: AppTheme.primaryBrown),
                SizedBox(width: 8),
                Flexible(child: Text('Bulk Generate Tables & QR')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isPro)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'ফ্রি প্ল্যানে আরও $remainingFreeটি টেবিল যোগ করা যাবে।',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.lightBrown),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: startController,
                          enabled: !isSubmitting,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Start #'),
                          onChanged: (_) => setDialogState(() => inlineError = null),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: countController,
                          enabled: !isSubmitting,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isPro ? 'Count (1-50)' : 'Count (1-$remainingFree)',
                          ),
                          onChanged: (_) => setDialogState(() => inlineError = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: prefixController,
                    enabled: !isSubmitting,
                    decoration: const InputDecoration(
                      labelText: 'Name Prefix',
                      hintText: 'Table',
                    ),
                    onChanged: (_) => setDialogState(() => inlineError = null),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundCream,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      previewNumbers.isEmpty
                          ? 'কোনো বৈধ টেবিল নম্বর পাওয়া যায়নি।'
                          : 'তৈরি হবে (${previewNumbers.length}টি): ${previewNumbers.take(8).map((n) => '${prefixController.text.trim().isEmpty ? 'Table' : prefixController.text.trim()} $n').join(', ')}${previewNumbers.length > 8 ? ' ...' : ''}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textDark),
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      inlineError!,
                      style: TextStyle(color: Colors.red.shade700, fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final start = int.tryParse(startController.text.trim());
                        final count = int.tryParse(countController.text.trim());
                        if (start == null || start < 1 || start > 1000) {
                          setDialogState(() {
                            inlineError = 'শুরুর নম্বর ১ থেকে ১০০০ এর মধ্যে দিন।';
                          });
                          return;
                        }
                        if (count == null || count < 1) {
                          setDialogState(() {
                            inlineError = 'কমপক্ষে ১টি টেবিল নির্বাচন করুন।';
                          });
                          return;
                        }
                        if (!isPro && count > remainingFree) {
                          setDialogState(() {
                            inlineError =
                                'ফ্রি প্ল্যানে সর্বোচ্চ আরও $remainingFreeটি টেবিল যোগ করা যাবে।';
                          });
                          return;
                        }
                        if (count > 50) {
                          setDialogState(() {
                            inlineError = 'একবারে সর্বোচ্চ ৫০টি টেবিল তৈরি করা যাবে।';
                          });
                          return;
                        }

                        final targets = computeTargetNumbers();
                        if (targets.isEmpty) {
                          setDialogState(() {
                            inlineError = 'তৈরি করার মতো কোনো নতুন টেবিল নম্বর নেই।';
                          });
                          return;
                        }

                        setDialogState(() {
                          isSubmitting = true;
                          inlineError = null;
                        });
                        try {
                          final created = await _tableService.addTablesBatch(
                            targets,
                            namePrefix: prefixController.text,
                          );
                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                          _showSnack('${created.length}টি টেবিল ও QR তৈরি হয়েছে!');
                        } catch (e) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              isSubmitting = false;
                              inlineError = e.toString().replaceFirst('Exception: ', '');
                            });
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Generate Tables'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        startController.dispose();
        countController.dispose();
        prefixController.dispose();
      });
    });
  }

  Future<bool> _confirmAndDeleteTable(TableModel table) async {
    bool isDeleting = false;
    String? errorMsg;

    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.delete_forever_rounded, color: Colors.red),
              const SizedBox(width: 8),
              Flexible(child: Text('Delete ${table.name}?')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'আপনি কি নিশ্চিতভাবে "${table.name}" (Table #${table.tableNumber}) ডিলিট করতে চান?',
                style: const TextStyle(fontSize: 14),
              ),
              if (table.status == 'occupied') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Text(
                    'সতর্কতা: এই টেবিলটি বর্তমানে Occupied অবস্থায় আছে। ডিলিট করলে এই টেবিলের পুরানো QR কোডটি আর কাজ করবে না।',
                    style: TextStyle(fontSize: 12.5, color: Colors.deepOrange),
                  ),
                ),
              ],
              if (errorMsg != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorMsg!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12.5),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isDeleting ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: isDeleting
                  ? null
                  : () async {
                      setDialogState(() {
                        isDeleting = true;
                        errorMsg = null;
                      });
                      try {
                        await _tableService.deleteTable(table.id);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                        _showSnack('${table.name} সফলভাবে ডিলিট হয়েছে!');
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            isDeleting = false;
                            errorMsg = 'ডিলিট ব্যর্থ হয়েছে: $e';
                          });
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              icon: isDeleting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    return deleted == true;
  }

  void _showQrDialog(TableModel table) {
    final qrData = _tableQrUrl(table);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.qr_code_2_rounded, color: AppTheme.primaryBrown),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'QR Code • ${table.name}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: SizedBox(
                    width: 200,
                    height: 200,
                    child: QrImageView(
                      data: qrData,
                      version: QrVersions.auto,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                      gapless: true,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Scan with phone camera to order',
                  style: TextStyle(color: AppTheme.lightBrown, fontSize: 12.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        context.go('/order/${table.id}');
                      },
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Open View'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _downloadTableQrPng(table),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.image_outlined, size: 16),
                      label: const Text('PNG'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _downloadTableQrPdf(table),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBrown,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.picture_as_pdf, size: 16),
                      label: const Text('PDF'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _printTableQr(table),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentGold,
                        foregroundColor: AppTheme.primaryBrown,
                      ),
                      icon: const Icon(Icons.print, size: 16),
                      label: const Text('Print'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showStatusDialog(TableModel table) {
    final nameController =
        TextEditingController(text: table.currentCustomerName ?? '');
    String selectedStatus = table.status;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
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
                  onChanged: isSaving
                      ? null
                      : (val) {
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
                    enabled: !isSaving,
                    decoration: const InputDecoration(labelText: 'Customer Name'),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      Navigator.pop(dialogContext);
                      await _confirmAndDeleteTable(table);
                    },
              child: const Text('Delete Table', style: TextStyle(color: Colors.red)),
            ),
            if (table.status == 'occupied')
              TextButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        setDialogState(() => isSaving = true);
                        try {
                          await _tableService.releaseTable(table.id);
                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                          _showSnack('${table.name} রিলিজ করা হয়েছে।');
                        } catch (e) {
                          if (dialogContext.mounted) {
                            setDialogState(() => isSaving = false);
                          }
                          _showSnack('রিলিজ ব্যর্থ হয়েছে: $e', isError: true);
                        }
                      },
                child: const Text('Release', style: TextStyle(color: Colors.orange)),
              ),
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      setDialogState(() => isSaving = true);
                      try {
                        await _tableService.updateTableStatus(
                          table.id,
                          selectedStatus,
                          customerName: selectedStatus == 'occupied'
                              ? nameController.text.trim()
                              : null,
                        );
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        _showSnack('${table.name} আপডেট হয়েছে।');
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() => isSaving = false);
                        }
                        _showSnack('আপডেট ব্যর্থ হয়েছে: $e', isError: true);
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Update'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      Future<void>.delayed(
        const Duration(milliseconds: 350),
        nameController.dispose,
      );
    });
  }

  // ── UI Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: StreamBuilder<List<TableModel>>(
        stream: _tableService.getTables(),
        builder: (context, snapshot) {
          final tables = snapshot.data ?? [];
          final availableCount =
              tables.where((t) => t.status != 'occupied').length;
          final occupiedCount = tables.length - availableCount;

          final filteredTables = _statusFilter == 'all'
              ? tables
              : (_statusFilter == 'occupied'
                  ? tables.where((t) => t.status == 'occupied').toList()
                  : tables.where((t) => t.status != 'occupied').toList());

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tables & QR (${tables.length})',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        Text(
                          '$availableCount Available • $occupiedCount Occupied',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.lightBrown,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (tables.isNotEmpty)
                        PopupMenuButton<String>(
                          tooltip: 'All Tables QR Actions',
                          enabled: !_isExportingBatch,
                          onSelected: (action) {
                            if (action == 'print_all') {
                              _exportAllTableQrs(tables, printDirect: true);
                            } else if (action == 'pdf_all') {
                              _exportAllTableQrs(tables, printDirect: false);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'print_all',
                              child: ListTile(
                                dense: true,
                                leading: Icon(Icons.print_outlined),
                                title: Text('Print All QRs (A4 Grid)'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'pdf_all',
                              child: ListTile(
                                dense: true,
                                leading: Icon(Icons.picture_as_pdf_outlined),
                                title: Text('Download All QRs PDF'),
                              ),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceWhite,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.primaryBrown.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _isExportingBatch
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.qr_code_scanner,
                                        size: 16,
                                        color: AppTheme.primaryBrown,
                                      ),
                                const SizedBox(width: 5),
                                const Text(
                                  'All QRs',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primaryBrown,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _showBulkGenerateDialog(tables),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryBrown,
                          side: BorderSide(
                            color: AppTheme.primaryBrown.withValues(alpha: 0.4),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.auto_awesome_motion, size: 16),
                        label: const Text('Bulk', style: TextStyle(fontSize: 12.5)),
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          if (!BillingService().isProActive &&
                              tables.length >= SubscriptionConfig.freeTableLimit) {
                            ProFeatureGate.showUpgradeDialog(
                              context,
                              title: 'টেবিল সীমা পূর্ণ',
                              message:
                                  'ফ্রি প্ল্যানে সর্বোচ্চ ${SubscriptionConfig.freeTableLimit}টি টেবিল তৈরি করা যায়। আনলিমিটেড টেবিল ও QR কোডের জন্য প্রো প্ল্যান নিন।',
                            );
                            return;
                          }
                          _showAddTableDialog(tables);
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Table'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('All (${tables.length})'),
                      selected: _statusFilter == 'all',
                      selectedColor: AppTheme.primaryBrown,
                      labelStyle: TextStyle(
                        color: _statusFilter == 'all'
                            ? Colors.white
                            : AppTheme.primaryBrown,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) => setState(() => _statusFilter = 'all'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('Available ($availableCount)'),
                      selected: _statusFilter == 'available',
                      selectedColor: Colors.green.shade700,
                      labelStyle: TextStyle(
                        color: _statusFilter == 'available'
                            ? Colors.white
                            : Colors.green.shade800,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) =>
                          setState(() => _statusFilter = 'available'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text('Occupied ($occupiedCount)'),
                      selected: _statusFilter == 'occupied',
                      selectedColor: Colors.orange.shade700,
                      labelStyle: TextStyle(
                        color: _statusFilter == 'occupied'
                            ? Colors.white
                            : Colors.orange.shade800,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) =>
                          setState(() => _statusFilter = 'occupied'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : snapshot.hasError
                        ? Center(
                            child: Text(
                              'টেবিল লোড করতে সমস্যা হয়েছে: ${snapshot.error}',
                              style: const TextStyle(color: Colors.red),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : filteredTables.isEmpty
                            ? const Center(
                                child: Text(
                                  'কোনো টেবিল পাওয়া যায়নি।',
                                  style: TextStyle(color: AppTheme.lightBrown),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.only(bottom: 16),
                                itemCount: filteredTables.length,
                                itemBuilder: (context, index) {
                                  final table = filteredTables[index];
                                  final bool isOccupied =
                                      table.status == 'occupied';
                                  final Color statusColor = isOccupied
                                      ? Colors.orange.shade700
                                      : Colors.green.shade700;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceWhite,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color:
                                            statusColor.withValues(alpha: 0.45),
                                        width: 1.3,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.03),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: InkWell(
                                      onTap: () => _showStatusDialog(table),
                                      borderRadius: BorderRadius.circular(14),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14.0),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 21,
                                              backgroundColor: statusColor
                                                  .withValues(alpha: 0.12),
                                              child: Text(
                                                'T${table.tableNumber}',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: statusColor,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          table.name,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 15.5,
                                                            color: AppTheme
                                                                .textDark,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: statusColor
                                                              .withValues(
                                                            alpha: 0.12,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                        ),
                                                        child: Text(
                                                          isOccupied
                                                              ? 'OCCUPIED'
                                                              : 'AVAILABLE',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: statusColor,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  if (isOccupied &&
                                                      table.currentCustomerName !=
                                                          null &&
                                                      table.currentCustomerName!
                                                          .isNotEmpty) ...[
                                                    const SizedBox(height: 3),
                                                    Text(
                                                      'Customer: ${table.currentCustomerName}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            AppTheme.lightBrown,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            if (isOccupied)
                                              IconButton(
                                                onPressed: () async {
                                                  try {
                                                    await _tableService
                                                        .releaseTable(table.id);
                                                    _showSnack(
                                                      '${table.name} রিলিজ হয়েছে।',
                                                    );
                                                  } catch (e) {
                                                    _showSnack(
                                                      'রিলিজ ব্যর্থ হয়েছে: $e',
                                                      isError: true,
                                                    );
                                                  }
                                                },
                                                icon: const Icon(
                                                  Icons.lock_open_rounded,
                                                  color: Colors.orange,
                                                  size: 20,
                                                ),
                                                tooltip: 'Release Table',
                                              ),
                                            IconButton(
                                              onPressed: () =>
                                                  _confirmAndDeleteTable(table),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.redAccent,
                                                size: 20,
                                              ),
                                              tooltip: 'Delete Table',
                                            ),
                                            const SizedBox(width: 2),
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  _showQrDialog(table),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppTheme.primaryBrown,
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 8,
                                                ),
                                                minimumSize: const Size(0, 34),
                                              ),
                                              icon: const Icon(
                                                Icons.qr_code,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'QR',
                                                style: TextStyle(fontSize: 12),
                                              ),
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
