import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/property.dart';
import '../models/room_inventory.dart';
import '../services/points_service.dart';
import '../utils/app_constants.dart';
import '../utils/inventory_columns.dart';

/// خدمة توليد ملف PDF بشكل احترافي، يحاكي جدول الإكسل الأصلي تمامًا
/// (رأس مزدوج، اتجاه RTL، خط عربي، ترويسة العمارة والتاريخ، تذييل بالصفحات)
class PdfService {
  static pw.Font? _regular;
  static pw.Font? _bold;

  static Future<void> _loadFonts() async {
    if (_regular != null && _bold != null) return;
    final regularData =
        await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    _regular = pw.Font.ttf(regularData);
    _bold = pw.Font.ttf(boldData);
  }

  /// يبني مستند PDF كامل ويعيده كبايتات جاهزة للمشاركة أو الطباعة.
  /// إذا مُرِّر [points]، يُضاف صف "مجموع النقاط" وملخص الإجمالي الكلي في
  /// نهاية المستند (يُستخدم حصريًا عند مشاركة "كشف النقاط" الداخلي - لا يظهر
  /// إطلاقًا في كشف المواد العادي المرسل للمورد).
  static Future<Uint8List> buildInventoryPdf({
    required Property property,
    required List<RoomInventory> rooms,
    PointsBreakdown? points,
  }) async {
    await _loadFonts();

    final doc = pw.Document();
    final theme = pw.ThemeData.withFont(base: _regular, bold: _bold);

    const rowsPerPage = 14; // لتقسيم الجدول على عدة صفحات إن لزم
    final chunks = <List<RoomInventory>>[];
    for (var i = 0; i < rooms.length; i += rowsPerPage) {
      chunks.add(rooms.sublist(
          i, i + rowsPerPage > rooms.length ? rooms.length : i + rowsPerPage));
    }
    if (chunks.isEmpty) chunks.add([]);

    for (var pageIndex = 0; pageIndex < chunks.length; pageIndex++) {
      doc.addPage(
        pw.Page(
          theme: theme,
          pageFormat: PdfPageFormat.a3.landscape,
          textDirection: pw.TextDirection.rtl,
          margin: const pw.EdgeInsets.all(18),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (pageIndex == 0) _buildHeader(property),
              if (pageIndex == 0) pw.SizedBox(height: 10),
              _buildTableHeader(),
              ..._buildTableRows(chunks[pageIndex],
                  startIndex: pageIndex * rowsPerPage + 1),
              if (pageIndex == chunks.length - 1) _buildTotalsRow(rooms),
              if (pageIndex == chunks.length - 1 && points != null) _buildPointsRow(points),
              if (pageIndex == chunks.length - 1 && points != null)
                pw.SizedBox(height: 8),
              if (pageIndex == chunks.length - 1 && points != null)
                _buildPointsSummary(points.grandTotal),
              pw.Spacer(),
              if (pageIndex == chunks.length - 1) _buildSignatureBlock(),
              _buildFooter(pageIndex + 1, chunks.length),
            ],
          ),
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _buildHeader(Property property) {
    final dateStr = DateFormat('yyyy/MM/dd').format(property.date);
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.blueGrey700, width: 1.2),
        borderRadius: pw.BorderRadius.circular(6),
        color: PdfColors.blueGrey50,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Center(
            child: pw.Text(
              'كشف حصر الكميات الكهربائية',
              style: pw.TextStyle(
                  font: _bold, fontSize: 20, color: PdfColors.blueGrey900),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('الاسم / العمارة:  ${property.name}',
                  style: pw.TextStyle(font: _bold, fontSize: 12)),
              pw.Text('الموقع:  ${property.location}',
                  style: pw.TextStyle(font: _regular, fontSize: 12)),
              pw.Text('الفني القائم بالجرد:  ${property.inspector}',
                  style: pw.TextStyle(font: _regular, fontSize: 12)),
              pw.Text('من تاريخ:  $dateStr',
                  style: pw.TextStyle(font: _bold, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  static List<int> get _flexInts =>
      InventoryColumns.columnFlex.map((f) => (f * 10).round()).toList();

  static pw.Widget _headerCell(String text, int flex, {double fontSize = 8}) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: pw.BoxDecoration(
          color: PdfColors.blueGrey800,
          border: pw.Border.all(color: PdfColors.white, width: 0.4),
        ),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
              font: _bold, fontSize: fontSize, color: PdfColors.white),
        ),
      ),
    );
  }

  /// يبني محتوى الخلية كنص عادي (رقم أو نص) بنفس ترتيب toPrintRow.
  static pw.Widget _cellContent(RoomInventory room, int columnIndex, int displayIndex) {
    return pw.Text(
      room.toPrintRow(displayIndex)[columnIndex],
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(font: _regular, fontSize: 7.5),
    );
  }

  static pw.Widget _buildTableHeader() {
    final flex = _flexInts;
    // تجميع الفلكس حسب مجموعات الرأس لبناء صف مدمج بصريًا
    final groupFlexes = <int>[];
    var cursor = 0;
    for (final span in InventoryColumns.groupSpans) {
      groupFlexes.add(
          flex.sublist(cursor, cursor + span).fold(0, (a, b) => a + b));
      cursor += span;
    }

    return pw.Column(
      children: [
        pw.Row(
          children: [
            for (var i = 0; i < InventoryColumns.groupHeaders.length; i++)
              _headerCell(
                  InventoryColumns.groupHeaders[i], groupFlexes[i],
                  fontSize: 9),
          ],
        ),
        pw.Row(
          children: [
            for (var i = 0; i < InventoryColumns.subHeaders.length; i++)
              _headerCell(InventoryColumns.subHeaders[i], flex[i],
                  fontSize: 7.5),
          ],
        ),
      ],
    );
  }

  static List<pw.Widget> _buildTableRows(List<RoomInventory> rooms,
      {required int startIndex}) {
    final flex = _flexInts;
    return [
      for (var i = 0; i < rooms.length; i++)
        pw.Row(
          children: [
            for (var c = 0; c < flex.length; c++)
              pw.Expanded(
                flex: flex[c],
                child: pw.Container(
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.symmetric(
                      vertical: 5, horizontal: 2),
                  decoration: pw.BoxDecoration(
                    color: i.isEven ? PdfColors.white : PdfColors.grey100,
                    border:
                        pw.Border.all(color: PdfColors.grey400, width: 0.4),
                  ),
                  child: _cellContent(rooms[i], c, startIndex + i),
                ),
              ),
          ],
        ),
    ];
  }

  static pw.Widget _buildTotalsRow(List<RoomInventory> rooms) {
    final flex = _flexInts;
    final totals = RoomInventory.computeTotals(rooms);
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.blueGrey900, width: 1.2)),
      ),
      child: pw.Row(
        children: [
          for (var c = 0; c < flex.length; c++)
            pw.Expanded(
              flex: flex[c],
              child: pw.Container(
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                decoration: pw.BoxDecoration(
                  color: PdfColors.amber100,
                  border: pw.Border.all(color: PdfColors.blueGrey700, width: 0.5),
                ),
                child: pw.Text(
                  totals[c],
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      font: _bold, fontSize: 8.5, color: PdfColors.blueGrey900),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildPointsRow(PointsBreakdown points) {
    final flex = _flexInts;
    return pw.Container(
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.deepPurple700, width: 1)),
      ),
      child: pw.Row(
        children: [
          for (var c = 0; c < flex.length; c++)
            pw.Expanded(
              flex: flex[c],
              child: pw.Container(
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                decoration: pw.BoxDecoration(
                  color: PdfColors.deepPurple50,
                  border: pw.Border.all(color: PdfColors.deepPurple200, width: 0.5),
                ),
                child: pw.Text(
                  points.legacyRow[c],
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      font: _bold, fontSize: 8.5, color: PdfColors.deepPurple900),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildPointsSummary(double grandTotal) {
    final display = grandTotal == grandTotal.roundToDouble()
        ? grandTotal.toInt().toString()
        : grandTotal.toStringAsFixed(1);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 14),
      decoration: pw.BoxDecoration(
        color: PdfColors.deepPurple50,
        border: pw.Border.all(color: PdfColors.deepPurple300, width: 1),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text('إجمالي نقاط العمارة:  ',
              style: pw.TextStyle(font: _regular, fontSize: 11, color: PdfColors.deepPurple900)),
          pw.Text('$display نقطة',
              style: pw.TextStyle(font: _bold, fontSize: 14, color: PdfColors.deepPurple900)),
        ],
      ),
    );
  }

  static pw.Widget _buildSignatureBlock() {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
      alignment: pw.Alignment.centerLeft,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(width: 160, height: 0.8, color: PdfColors.blueGrey400),
          pw.SizedBox(height: 4),
          pw.Text('توقيع المقاول',
              style: pw.TextStyle(font: _regular, fontSize: 9, color: PdfColors.grey600)),
          pw.SizedBox(height: 2),
          pw.Text(AppConstants.contractorName,
              style: pw.TextStyle(font: _bold, fontSize: 13, color: PdfColors.blueGrey900)),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(int page, int totalPages) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text('تم الإنشاء بواسطة تطبيق كشف حصر الكميات الكهربائية',
            style: pw.TextStyle(font: _regular, fontSize: 8, color: PdfColors.grey600)),
        pw.Text('صفحة $page من $totalPages',
            style: pw.TextStyle(font: _regular, fontSize: 8, color: PdfColors.grey600)),
      ],
    );
  }
}
