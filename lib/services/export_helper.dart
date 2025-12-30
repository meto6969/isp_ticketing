import 'dart:typed_data'; // ✅ ضروري لتعريف Uint8List
// 👇 هذا السطر هو الأهم لحل مشكلة TextCellValue و Sheet
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:universal_html/html.dart' as html;
import 'package:cross_file/cross_file.dart';

class ExportHelper {

  static Future<void> exportToExcel(List<Map<String, dynamic>> dataList) async {
    // 1. إنشاء ملف Excel
    var excel = Excel.createExcel();

    // 2. إعداد الورقة
    String sheetName = "التقرير المالي";

    // محاولة إعادة التسمية (قد تختلف حسب الإصدار)
    try {
      // إذا كانت الورقة الافتراضية موجودة، نغير اسمها
      if (excel.sheets.containsKey('Sheet1')) {
        excel.rename('Sheet1', sheetName);
      }
    } catch (e) {
      print("تنبيه: $e");
    }

    // الوصول للورقة (أو إنشاؤها إذا لم تكن موجودة)
    Sheet sheet = excel[sheetName];

    // جعل الاتجاه من اليمين لليسار
    sheet.isRTL = true;

    // 3. العناوين
    List<String> headers = [
      'المعرف', 'اسم المشترك', 'نوع العملية', 'التاريخ',
      'المبلغ المستلم', 'كلفة المواد', 'الخصم', 'الصافي (الربح)',
      'الفني المسؤول', 'حالة التذكرة'
    ];

    // إضافة صف العناوين
    sheet.appendRow(headers.map((e) => TextCellValue(e)).toList());

    // 4. تعبئة البيانات
    for (var item in dataList) {
      double received = double.tryParse(item['receivedAmount']?.toString() ?? '0') ?? 0;
      double cost = double.tryParse(item['materialCost']?.toString() ?? '0') ?? 0;
      double discount = double.tryParse(item['discount']?.toString() ?? '0') ?? 0;
      double netProfit = received - cost - discount;

      String dateStr = item['dateCreated'] ?? '';
      try {
        DateTime dt = DateTime.parse(dateStr);
        dateStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
      } catch (e) {}

      List<CellValue> row = [
        TextCellValue(item['id']?.toString() ?? '-'),
        TextCellValue(item['customerName'] ?? 'بدون اسم'),
        TextCellValue(item['operationType'] ?? '-'),
        TextCellValue(dateStr),
        DoubleCellValue(received),
        DoubleCellValue(cost),
        DoubleCellValue(discount),
        DoubleCellValue(netProfit),
        TextCellValue(item['technician'] ?? '-'),
        TextCellValue(item['status'] ?? '-'),
      ];

      sheet.appendRow(row);
    }

    // 5. الحفظ
    var fileBytes = excel.save();

    if (fileBytes == null) return;

    String fileName = "Financial_Report_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.xlsx";

    // 6. التنزيل حسب المنصة
    if (kIsWeb) {
      final blob = html.Blob([fileBytes], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.document.createElement('a') as html.AnchorElement
        ..href = url
        ..style.display = 'none'
        ..download = fileName;
      html.document.body!.children.add(anchor);
      anchor.click();
      html.document.body!.children.remove(anchor);
      html.Url.revokeObjectUrl(url);
    } else {
      final uint8List = Uint8List.fromList(fileBytes);
      final xFile = XFile.fromData(
          uint8List,
          mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          name: fileName
      );

      await Share.shareXFiles([xFile], text: 'إليك التقرير المالي 📊');
    }
  }
}