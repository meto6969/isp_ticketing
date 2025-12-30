import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart' as intl;

class PdfService {
  Future<pw.Font> _loadArabicFont() async {
    // تأكد أنك وضعت الملف الصحيح (Static) في هذا المسار
    final fontData = await rootBundle.load("assets/fonts/Cairo-Regular.ttf");
    return pw.Font.ttf(fontData);
  }

  Future<Uint8List> generatePdfBytes(Map<String, dynamic> data, String ticketId) async {
    final font = await _loadArabicFont();
    final doc = pw.Document();
    _buildPage(doc, font, data, ticketId);
    return await doc.save();
  }

  Future<void> printTicket(Map<String, dynamic> data, String ticketId) async {
    final font = await _loadArabicFont();
    final doc = pw.Document();
    _buildPage(doc, font, data, ticketId);
    await Printing.layoutPdf(onLayout: (PdfPageFormat format) async => doc.save());
  }

  void _buildPage(pw.Document doc, pw.Font font, Map<String, dynamic> data, String ticketId) {
    double subPrice = double.tryParse(data['subscriptionCost']?.toString() ?? '0') ?? 0;
    double extraCost = double.tryParse(data['extra_cost']?.toString() ?? '0') ?? 0;
    double total = subPrice + extraCost;

    final numberFormat = intl.NumberFormat("#,##0", "en_US");
    String technicianName = data['closed_by'] ?? data['technician'] ?? 'غير محدد';

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        // ✅ نستخدم الخط للنوعين العادي والعريض
        theme: pw.ThemeData.withFont(base: font, bold: font),
        // ✅ نجعل الاتجاه الافتراضي يمين-يسار للغة العربية
        textDirection: pw.TextDirection.rtl,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // العنوان
              pw.Center(
                  child: pw.Text("نظام فلاي نت - Fly Net System",
                      style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
                      textDirection: pw.TextDirection.rtl // تأكيد الاتجاه
                  )
              ),
              pw.Center(child: pw.Text("وصل استلام / فاتورة صيانة", style: const pw.TextStyle(fontSize: 14))),
              pw.Divider(),
              pw.SizedBox(height: 20),

              // البيانات
              _buildRow("رقم التذكرة:", "#${ticketId.substring(0, 5)}"),
              _buildRow("تاريخ الإغلاق:", _formatDate(DateTime.now())),
              _buildRow("اسم الفني:", technicianName),
              _buildRow("اسم المشترك:", data['customerName'] ?? ''),
              _buildRow("رقم الهاتف:", data['phone'] ?? ''),
              _buildRow("العنوان:", data['address'] ?? ''),
              _buildRow("نوع العملية:", data['operationType'] ?? ''),

              pw.SizedBox(height: 20),
              pw.Divider(),

              pw.Text("التفاصيل المالية:", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),

              // الجدول
              pw.Table(
                border: pw.TableBorder.all(),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2), // البند
                  1: const pw.FlexColumnWidth(1), // القيمة
                },
                children: [
                  _buildTableRow("البند", "القيمة"),
                  _buildTableRow("سعر الاشتراك (${data['months_count']} أشهر)", "${numberFormat.format(subPrice)} د.ع"),
                  _buildTableRow("كلفة مواد إضافية", "${numberFormat.format(extraCost)} د.ع"),
                ],
              ),

              pw.SizedBox(height: 10),
              pw.Container(
                alignment: pw.Alignment.centerLeft,
                child: pw.Text("المجموع الكلي: ${numberFormat.format(total)} د.ع",
                    style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800),
                    textDirection: pw.TextDirection.rtl
                ),
              ),

              pw.SizedBox(height: 50),

              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(children: [pw.Text("توقيع الفني"), pw.SizedBox(height: 30), pw.Text("....................")]),
                  pw.Column(children: [pw.Text("توقيع المشترك"), pw.SizedBox(height: 30), pw.Text("....................")]),
                ],
              ),

              pw.Spacer(),
              pw.Center(child: pw.Text("شكراً لاختياركم Fly Net", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey))),
            ],
          );
        },
      ),
    );
  }

  pw.Widget _buildRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          // ✅ نعكس ترتيب النص الإنجليزي والأرقام إذا لزم الأمر، لكن مع الخط الصحيح لن نحتاج ذلك
          pw.Text(value, textDirection: pw.TextDirection.rtl),
        ],
      ),
    );
  }

  pw.TableRow _buildTableRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(label)),
        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(value)),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final format = intl.DateFormat('yyyy-MM-dd HH:mm');
    return format.format(date);
  }
}