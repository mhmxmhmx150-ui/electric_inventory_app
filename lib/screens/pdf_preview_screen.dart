import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/property.dart';
import '../models/room_inventory.dart';
import '../services/pdf_service.dart';

/// شاشة معاينة قبل الطباعة - تدعم التكبير/التصغير الاحترافي (Pinch to Zoom)
/// وتنقل الصفحات، مبنية على ودجت PdfPreview الجاهزة من مكتبة printing
class PdfPreviewScreen extends StatelessWidget {
  final Property property;
  final List<RoomInventory> rooms;

  const PdfPreviewScreen({super.key, required this.property, required this.rooms});

  @override
  Widget build(BuildContext context) {
    final safeName = property.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return Scaffold(
      appBar: AppBar(title: Text('معاينة الطباعة - ${property.name}')),
      body: PdfPreview(
        build: (format) =>
            PdfService.buildInventoryPdf(property: property, rooms: rooms),
        pdfFileName: 'حصر_$safeName.pdf',
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        useActions: true,
        allowPrinting: true,
        allowSharing: true,
        maxPageWidth: 1000,
        loadingWidget: const Center(child: CircularProgressIndicator()),
        previewPageMargin: const EdgeInsets.all(12),
      ),
    );
  }
}
