import 'package:flutter/material.dart';

import '../services/table_schema_service.dart';
import 'table_structure_panel.dart';

/// الشريط الجانبي (Drawer) لإدارة هيكل الجدول من داخل شاشة الجدول التفاعلي.
class TableStructureDrawer extends StatelessWidget {
  final TableSchemaController controller;

  const TableStructureDrawer({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final panel = TableStructurePanel(controller: controller);
    return Drawer(
      width: 340,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              decoration: BoxDecoration(color: scheme.primaryContainer),
              child: Row(
                children: [
                  Icon(Icons.dashboard_customize_outlined, color: scheme.onPrimaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'هيكل الجدول',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'استعادة الهيكل الافتراضي',
                    icon: Icon(Icons.restore, color: scheme.onPrimaryContainer),
                    onPressed: () => panel.confirmReset(context),
                  ),
                ],
              ),
            ),
            Expanded(child: panel),
          ],
        ),
      ),
    );
  }
}
