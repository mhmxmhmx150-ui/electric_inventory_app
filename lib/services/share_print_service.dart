import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/property.dart';
import '../models/room_inventory.dart';
import 'excel_service.dart';
import 'pdf_service.dart';
import 'points_service.dart';

/// يجمع بين توليد الملفات (PDF / Excel) وعمليتي المشاركة والطباعة
class SharePrintService {
  /// يعرض معاينة الطباعة مباشرة (يدعم الطباعة الفعلية على طابعة أو حفظ PDF)
  /// - كشف مواد فقط دائمًا، بدون أي أثر للنقاط، مهما كانت حالة العرض داخل الشاشة
  static Future<void> printInventory({
    required Property property,
    required List<RoomInventory> rooms,
  }) async {
    await Printing.layoutPdf(
      onLayout: (format) =>
          PdfService.buildInventoryPdf(property: property, rooms: rooms),
      name: 'حصر_${property.name}',
    );
  }

  /// يشارك التقرير كملف PDF عبر واتساب / بريد / أي تطبيق آخر - كشف مواد فقط
  static Future<void> sharePdf({
    required Property property,
    required List<RoomInventory> rooms,
  }) async {
    final bytes =
        await PdfService.buildInventoryPdf(property: property, rooms: rooms);
    final dir = await getTemporaryDirectory();
    final safeName = property.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${dir.path}/حصر_$safeName.pdf');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'كشف حصر الكميات الكهربائية - ${property.name}',
        subject: 'جرد ${property.name}',
      ),
    );
  }

  /// يشارك التقرير كملف Excel مطابق تمامًا لتنسيق الملف الأصلي - كشف مواد فقط
  static Future<void> shareExcel({
    required Property property,
    required List<RoomInventory> rooms,
  }) async {
    final file =
        await ExcelService.buildInventoryExcel(property: property, rooms: rooms);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'كشف حصر الكميات الكهربائية (Excel) - ${property.name}',
        subject: 'جرد ${property.name}',
      ),
    );
  }

  /// مشاركة "كشف النقاط" الداخلي (PDF) - يتطلّب فعلًا صريحًا ومنفصلًا من
  /// المستخدم دائمًا، ولا يتأثر بحالة إظهار/إخفاء صف النقاط داخل الشاشة، حتى
  /// لا يُرسَل بالخطأ لمورد المواد
  static Future<void> sharePointsPdf({
    required Property property,
    required List<RoomInventory> rooms,
    required PointsBreakdown points,
  }) async {
    final bytes = await PdfService.buildInventoryPdf(
        property: property, rooms: rooms, points: points);
    final dir = await getTemporaryDirectory();
    final safeName = property.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${dir.path}/نقاط_$safeName.pdf');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'كشف النقاط (داخلي) - ${property.name}',
        subject: 'نقاط ${property.name}',
      ),
    );
  }

  /// مشاركة "كشف النقاط" الداخلي (Excel)
  static Future<void> sharePointsExcel({
    required Property property,
    required List<RoomInventory> rooms,
    required PointsBreakdown points,
  }) async {
    final file = await ExcelService.buildInventoryExcel(
        property: property, rooms: rooms, points: points);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'كشف النقاط (داخلي - Excel) - ${property.name}',
        subject: 'نقاط ${property.name}',
      ),
    );
  }
}
