import 'dart:io';
import 'package:excel/excel.dart' as xls;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../models/property.dart';
import '../models/room_inventory.dart';
import '../services/points_service.dart';
import '../utils/app_constants.dart';
import '../utils/inventory_columns.dart';

/// خدمة تصدير كشف الجرد إلى ملف Excel (.xlsx) بتنسيق عربي احترافي (RTL) يطابق
/// شكل ملف الإكسل الأصلي وشكل ملف الـ PDF معًا: رأس مزدوج مدمج، ألوان وحدود
/// واضحة، صفوف متبادلة الظل، وصف "الإجمالي" في النهاية.
class ExcelService {
  // ألوان تطابق نفس هوية PDF (Blue-Grey + Amber للإجمالي)
  static final _headerColor = xls.ExcelColor.fromHexString('#37474F');
  static final _headerText = xls.ExcelColor.fromHexString('#FFFFFF');
  static final _altRowColor = xls.ExcelColor.fromHexString('#F5F5F5');
  static final _totalsColor = xls.ExcelColor.fromHexString('#FFECB3');
  static final _pointsColor = xls.ExcelColor.fromHexString('#EDE7F6');
  static final _pointsHeaderColor = xls.ExcelColor.fromHexString('#5E35B1');
  static final _titleBg = xls.ExcelColor.fromHexString('#ECEFF1');
  static final _borderColor = xls.ExcelColor.fromHexString('#B0BEC5');

  static xls.Border get _thinBorder =>
      xls.Border(borderStyle: xls.BorderStyle.Thin, borderColorHex: _borderColor);

  static xls.CellStyle _borderedStyle({
    xls.ExcelColor? bg,
    xls.ExcelColor? fontColor,
    bool bold = false,
    xls.HorizontalAlign align = xls.HorizontalAlign.Right,
    int? fontSize,
  }) {
    return xls.CellStyle(
      bold: bold,
      fontSize: fontSize,
      backgroundColorHex: bg ?? xls.ExcelColor.none,
      fontColorHex: fontColor ?? xls.ExcelColor.black,
      horizontalAlign: align,
      verticalAlign: xls.VerticalAlign.Center,
      leftBorder: _thinBorder,
      rightBorder: _thinBorder,
      topBorder: _thinBorder,
      bottomBorder: _thinBorder,
    );
  }

  static Future<File> buildInventoryExcel({
    required Property property,
    required List<RoomInventory> rooms,
    PointsBreakdown? points,
  }) async {
    final book = xls.Excel.createExcel();
    const sheetName = 'كشف حصر الكميات الكهربائية';
    final sheet = book[sheetName];
    book.delete('Sheet1');

    // تنسيق عربي: الورقة بالكامل من اليمين لليسار
    sheet.isRTL = true;

    final totalCols = InventoryColumns.subHeaders.length;

    // ---- عنوان الملف (صف مدموج) ----
    sheet.merge(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        xls.CellIndex.indexByColumnRow(columnIndex: totalCols - 1, rowIndex: 0));
    final titleCell =
        sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
    titleCell.value = xls.TextCellValue('كشف حصر الكميات الكهربائية');
    titleCell.cellStyle = _borderedStyle(
      bg: _titleBg,
      bold: true,
      fontSize: 16,
      align: xls.HorizontalAlign.Center,
    );
    sheet.setRowHeight(0, 26);

    // ---- صف بيانات العمارة/التاريخ ----
    final dateStr = DateFormat('yyyy/MM/dd').format(property.date);
    sheet.merge(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        xls.CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: 1));
    final infoCell1 =
        sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1));
    infoCell1.value = xls.TextCellValue(
        'الاسم / العمارة: ${property.name}   |   الموقع: ${property.location}');
    infoCell1.cellStyle = _borderedStyle(bg: _titleBg, bold: true);

    sheet.merge(xls.CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: 1),
        xls.CellIndex.indexByColumnRow(columnIndex: totalCols - 1, rowIndex: 1));
    final infoCell2 = sheet
        .cell(xls.CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: 1));
    infoCell2.value =
        xls.TextCellValue('من تاريخ: $dateStr   |   الفني: ${property.inspector}');
    infoCell2.cellStyle = _borderedStyle(bg: _titleBg, bold: true);

    // ---- الرأس المزدوج (صفين 2 و 3، فهرسة من صفر) ----
    const headerRow1 = 2;
    const headerRow2 = 3;
    var col = 0;
    for (var i = 0; i < InventoryColumns.groupHeaders.length; i++) {
      final span = InventoryColumns.groupSpans[i];
      if (span > 1) {
        sheet.merge(
          xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: headerRow1),
          xls.CellIndex.indexByColumnRow(
              columnIndex: col + span - 1, rowIndex: headerRow1),
        );
      } else {
        sheet.merge(
          xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: headerRow1),
          xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: headerRow2),
        );
      }
      final cell = sheet.cell(
          xls.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: headerRow1));
      cell.value = xls.TextCellValue(InventoryColumns.groupHeaders[i]);
      cell.cellStyle = _borderedStyle(
        bg: _headerColor,
        fontColor: _headerText,
        bold: true,
        align: xls.HorizontalAlign.Center,
      );
      col += span;
    }

    for (var c = 0; c < totalCols; c++) {
      final cell = sheet.cell(
          xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow2));
      cell.value = xls.TextCellValue(InventoryColumns.subHeaders[c]);
      cell.cellStyle = _borderedStyle(
        bg: _headerColor,
        fontColor: _headerText,
        bold: true,
        align: xls.HorizontalAlign.Center,
        fontSize: 10,
      );
    }
    sheet.setRowHeight(headerRow1, 20);
    sheet.setRowHeight(headerRow2, 20);

    // ---- صفوف البيانات (بتظليل متبادل احترافي) ----
    var rowIdx = headerRow2 + 1;
    for (var i = 0; i < rooms.length; i++) {
      final values = rooms[i].toPrintRow(i + 1);
      final isAlt = i.isOdd;
      for (var c = 0; c < values.length; c++) {
        final cell = sheet.cell(
            xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
        cell.value = xls.TextCellValue(values[c]);
        cell.cellStyle = _borderedStyle(
          bg: isAlt ? _altRowColor : xls.ExcelColor.white,
          align: c == 1 ? xls.HorizontalAlign.Right : xls.HorizontalAlign.Center,
        );
      }
      rowIdx++;
    }

    // ---- صف الإجمالي (بلون مميز يطابق نفس أسلوب PDF) ----
    final totals = RoomInventory.computeTotals(rooms);
    for (var c = 0; c < totals.length; c++) {
      final cell = sheet.cell(
          xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
      cell.value = xls.TextCellValue(totals[c]);
      cell.cellStyle = _borderedStyle(
        bg: _totalsColor,
        bold: true,
        align: c == 1 ? xls.HorizontalAlign.Right : xls.HorizontalAlign.Center,
      );
    }
    rowIdx++;

    // ---- صف "مجموع النقاط" (يُدرج فقط عند مشاركة كشف النقاط الداخلي) ----
    if (points != null) {
      for (var c = 0; c < points.legacyRow.length; c++) {
        final cell = sheet.cell(
            xls.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
        cell.value = xls.TextCellValue(points.legacyRow[c]);
        cell.cellStyle = _borderedStyle(
          bg: _pointsColor,
          bold: true,
          align: c == 1 ? xls.HorizontalAlign.Right : xls.HorizontalAlign.Center,
        );
      }
      rowIdx++;

      final display = points.grandTotal == points.grandTotal.roundToDouble()
          ? points.grandTotal.toInt().toString()
          : points.grandTotal.toStringAsFixed(1);
      sheet.merge(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx),
          xls.CellIndex.indexByColumnRow(columnIndex: totalCols - 1, rowIndex: rowIdx));
      final summaryCell =
          sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx));
      summaryCell.value = xls.TextCellValue('إجمالي نقاط العمارة: $display نقطة');
      summaryCell.cellStyle = _borderedStyle(
        bg: _pointsHeaderColor,
        fontColor: _headerText,
        bold: true,
        align: xls.HorizontalAlign.Center,
        fontSize: 13,
      );
      sheet.setRowHeight(rowIdx, 22);
      rowIdx++;
    }

    // ---- صف توقيع المقاول ----
    rowIdx += 1;
    sheet.merge(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx),
        xls.CellIndex.indexByColumnRow(columnIndex: totalCols - 1, rowIndex: rowIdx));
    final sigCell =
        sheet.cell(xls.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx));
    sigCell.value =
        xls.TextCellValue('توقيع المقاول: ${AppConstants.contractorName}');
    sigCell.cellStyle = _borderedStyle(bold: true, align: xls.HorizontalAlign.Right);

    // ---- عرض الأعمدة + تجميد صفوف الرأس لتسهيل التمرير ----
    sheet.setColumnWidth(0, 5);
    sheet.setColumnWidth(1, 14);
    for (var c = 2; c < totalCols - 1; c++) {
      sheet.setColumnWidth(c, 8);
    }
    sheet.setColumnWidth(totalCols - 1, 20);

    final dir = await getTemporaryDirectory();
    final safeName = property.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final safeDate = dateStr.replaceAll('/', '-');
    final file = File('${dir.path}/حصر_${safeName}_$safeDate.xlsx');
    final bytes = book.encode();
    await file.writeAsBytes(bytes!, flush: true);
    return file;
  }
}
