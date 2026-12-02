import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/order_model.dart';

class PdfFontHelper {
  static pw.Font? _regularFont;
  static pw.Font? _boldFont;

  static final RegExp _bengaliRegex = RegExp(r'[\u0980-\u09FF]');

  static bool hasBengali(String text) => _bengaliRegex.hasMatch(text);

  /// Loads and caches Noto Sans Bengali Regular & Bold for vector PDF text.
  static Future<pw.ThemeData> getBengaliTheme() async {
    _regularFont ??= await PdfGoogleFonts.notoSansBengaliRegular();
    _boldFont ??= await PdfGoogleFonts.notoSansBengaliBold();
    return pw.ThemeData.withFont(
      base: _regularFont!,
      bold: _boldFont!,
      fontFallback: [_regularFont!, _boldFont!],
    );
  }

  /// Renders text with Flutter's native HarfBuzz text shaper to a crisp PNG
  /// so Bengali conjuncts (যুক্তবর্ণ) and vowel signs never break in PDFs.
  static Future<pw.MemoryImage?> renderTextImageIfBengali(
    String text, {
    double fontSize = 12,
    bool isBold = false,
    Color color = Colors.black,
    double maxWidth = 400,
    TextAlign textAlign = TextAlign.left,
  }) async {
    if (!hasBengali(text)) return null;

    const double scale = 3.0;
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize * scale,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          color: color,
          height: 1.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    );

    textPainter.layout(maxWidth: maxWidth * scale);
    final int width = textPainter.width.ceil().clamp(1, 2400);
    final int height = textPainter.height.ceil().clamp(1, 1200);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    textPainter.paint(canvas, Offset.zero);
    final picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (byteData == null) return null;
    return pw.MemoryImage(byteData.buffer.asUint8List());
  }

  /// Returns a pre-rendered crisp Bengali image if available, otherwise vector pw.Text.
  static pw.Widget textWidget(
    String text, {
    pw.MemoryImage? preRendered,
    double fontSize = 12,
    bool isBold = false,
    PdfColor? color,
    pw.TextAlign? textAlign,
  }) {
    if (preRendered != null) {
      return pw.Image(
        preRendered,
        height: fontSize * 1.35,
        fit: pw.BoxFit.contain,
        alignment: textAlign == pw.TextAlign.center
            ? pw.Alignment.center
            : pw.Alignment.centerLeft,
      );
    }
    return pw.Text(
      text,
      textAlign: textAlign,
      style: pw.TextStyle(
        fontSize: fontSize,
        fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color,
      ),
    );
  }

  /// Shared Bengali-safe POS Receipt PDF builder used across Dashboard, Live Orders,
  /// Order History, and Customer Ordering.
  static Future<pw.Document> buildPosReceiptPdf(
    OrderModel order,
    String shopName, {
    String subtitle = 'CASH RECEIPT / POS',
    String? tableLabelOverride,
  }) async {
    final doc = pw.Document();
    final theme = await getBengaliTheme();

    final shopImg = await renderTextImageIfBengali(
      shopName,
      fontSize: 16,
      isBold: true,
      maxWidth: 200,
      textAlign: TextAlign.center,
    );
    final tableText = tableLabelOverride ?? 'Table: Table ${order.tableNumber}';
    final tableImg = await renderTextImageIfBengali(
      tableText,
      fontSize: 12,
      isBold: true,
      maxWidth: 200,
    );
    final customerImg = await renderTextImageIfBengali(
      'Customer: ${order.customerName}',
      fontSize: 11,
      maxWidth: 200,
    );

    final itemImgs = <pw.MemoryImage?>[];
    for (final item in order.items) {
      itemImgs.add(
        await renderTextImageIfBengali(
          '${item.name} x${item.quantity}',
          fontSize: 10,
          maxWidth: 145,
        ),
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Theme(
            data: theme,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: textWidget(
                    shopName,
                    preRendered: shopImg,
                    fontSize: 16,
                    isBold: true,
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9.5)),
                ),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                textWidget(
                  tableText,
                  preRendered: tableImg,
                  fontSize: 12,
                  isBold: true,
                ),
                pw.SizedBox(height: 2),
                textWidget(
                  'Customer: ${order.customerName}',
                  preRendered: customerImg,
                  fontSize: 11,
                ),
                pw.Text(
                  'Time: ${order.createdAt.toLocal().toString().split('.')[0]}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Text('ITEMS',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                ...List.generate(order.items.length, (i) {
                  final item = order.items[i];
                  return pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 2),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: textWidget(
                            '${item.name} x${item.quantity}',
                            preRendered: itemImgs[i],
                            fontSize: 10,
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Text(
                          'Tk ${(item.price * item.quantity).toStringAsFixed(0)}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ],
                    ),
                  );
                }),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('TOTAL:',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Tk ${order.totalPrice.toStringAsFixed(0)}',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Text('Payment: ${order.paymentStatus.toUpperCase()}',
                    style: const pw.TextStyle(fontSize: 10)),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.Center(
                  child: pw.Text('Thank you for dining with us!',
                      style: const pw.TextStyle(fontSize: 10)),
                ),
              ],
            ),
          );
        },
      ),
    );

    return doc;
  }
}
