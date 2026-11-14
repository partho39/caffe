import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../models/customer_model.dart';

class LoyaltyCardService {
  static Future<pw.Document> generateBusinessCardPdf(CustomerModel customer, String shopName) async {
    final doc = pw.Document();
    final bengaliFont = await PdfGoogleFonts.notoSansBengaliRegular();

    // Standard Business Card format: 85 x 55 mm in points (approx 241 x 155 pt) with 0 margin for clean rectangular PNG export
    const businessCardFormat = PdfPageFormat(241, 155, marginAll: 0);
    final scanUrl = 'https://coffeshop-b6ace.web.app/#/order?card=${customer.cardCode}';

    doc.addPage(
      pw.Page(
        pageFormat: businessCardFormat,
        build: (pw.Context context) {
          return pw.Theme(
            data: pw.ThemeData.withFont(base: bengaliFont),
            child: pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF2C221E), // Dark brown / coffee theme
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
                border: pw.Border.all(color: PdfColor.fromInt(0xFFD4AF37), width: 2), // Accent gold
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    flex: 3,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text(
                          shopName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(0xFFD4AF37),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'VIP LOYALTY CARD',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                            letterSpacing: 1.5,
                          ),
                        ),
                        pw.Spacer(),
                        pw.Text(
                          customer.name,
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Card ID: ${customer.cardCode}',
                          style: pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey300,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: scanUrl,
                          width: 60,
                          height: 60,
                          color: PdfColors.white,
                          backgroundColor: PdfColor.fromInt(0xFF2C221E),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Scan to Order',
                          style: pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.grey400,
                          ),
                          textAlign: pw.TextAlign.center,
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
    );

    return doc;
  }

  static Future<void> downloadBusinessCard(CustomerModel customer, String shopName) async {
    final doc = await generateBusinessCardPdf(customer, shopName);
    final pdfBytes = await doc.save();

    // Ultra HD PNG generation at 400 DPI
    await for (var page in Printing.raster(pdfBytes, pages: [0], dpi: 400)) {
      final pngBytes = await page.toPng();
      await Printing.sharePdf(bytes: pngBytes, filename: 'LoyaltyCard_${customer.cardCode}.png');
      break;
    }
  }
}
