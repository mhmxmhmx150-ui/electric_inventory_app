import 'package:flutter/material.dart';

import '../services/table_schema_service.dart';
import '../widgets/table_structure_panel.dart';

/// شاشة مستقلة كاملة لإدارة هيكل الجدول (الأقسام والأعمدة) - يُفتح من
/// الشريط الجانبي الرئيسي للتطبيق، ويؤثر مباشرة على جدول كل العمارات
/// (الهيكل الديناميكي مشترك بينها جميعًا).
class TableStructureScreen extends StatefulWidget {
  const TableStructureScreen({super.key});

  @override
  State<TableStructureScreen> createState() => _TableStructureScreenState();
}

class _TableStructureScreenState extends State<TableStructureScreen> {
  TableSchemaController? _controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ctrl = await TableSchemaController.load();
    if (mounted) setState(() => _controller = ctrl);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('هيكل الجدول'),
        actions: [
          if (_controller != null)
            IconButton(
              tooltip: 'استعادة الهيكل الافتراضي',
              icon: const Icon(Icons.restore),
              onPressed: () =>
                  TableStructurePanel(controller: _controller!).confirmReset(context),
            ),
        ],
      ),
      body: _controller == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'التعديلات هنا تنطبق على جدول كل العمارات في التطبيق',
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: TableStructurePanel(controller: _controller!)),
              ],
            ),
    );
  }
}
