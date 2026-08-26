import 'package:flutter/material.dart';

import '../models/table_schema.dart';
import '../services/table_schema_service.dart';
import '../utils/app_colors.dart';

/// المحتوى الفعلي لإدارة "هيكل الجدول" (الأقسام والأعمدة) - Widget مستقل
/// قابل لإعادة الاستخدام: يُعرض إمّا داخل Drawer (من شاشة الجدول) أو داخل
/// شاشة كاملة مستقلة (من الشريط الجانبي الرئيسي)، بنفس التصميم والسلوك.
///
/// يدعم سحب وإفلات لإعادة ترتيب الأقسام (بالمقبض الظاهر بجانب رقم القسم)
/// وإعادة ترتيب الأعمدة الفرعية داخل كل قسم (بالمقبض بجانب كل عمود).
class TableStructurePanel extends StatelessWidget {
  final TableSchemaController controller;

  const TableStructurePanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final sections = controller.schema.sections;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: sections.isEmpty
                  ? _emptyState(context)
                  : ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 100),
                      buildDefaultDragHandles: false,
                      itemCount: sections.length,
                      onReorder: (oldIndex, newIndex) =>
                          controller.reorderSection(oldIndex, newIndex),
                      itemBuilder: (context, i) =>
                          _sectionCard(context, sections[i], i),
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                child: FilledButton.icon(
                  onPressed: () => _addSectionDialog(context),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة قسم رئيسي جديد'),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _emptyState(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.view_column_outlined, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text('لا توجد أقسام في الجدول بعد',
                style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('اضغط "إضافة قسم رئيسي جديد" بالأسفل للبدء',
                style: TextStyle(color: scheme.outline, fontSize: 12), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, TableSection section, int index) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      // مفتاح فريد إلزامي على العنصر الجذر مباشرةً حتى تعمل إعادة الترتيب
      // بالسحب والإفلات بشكل صحيح (ReorderableListView.builder)
      key: ValueKey('section_card_${section.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('section_${section.id}'),
          tilePadding: const EdgeInsets.only(right: 6, left: 6),
          childrenPadding: const EdgeInsets.only(bottom: 10),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // مقبض سحب مخصّص لإعادة ترتيب الأقسام دون تعارض مع الضغط
              // لفتح/طي القسم نفسه
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                  child: Icon(Icons.drag_indicator, size: 18, color: scheme.outline),
                ),
              ),
              const SizedBox(width: 4),
              CircleAvatar(
                radius: 14,
                backgroundColor: scheme.primaryContainer,
                child: Text('${index + 1}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer)),
              ),
            ],
          ),
          title: Text(
            section.label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
          ),
          subtitle: Text(
            section.columns.isEmpty ? 'بدون أعمدة فرعية' : '${section.columns.length} عمود فرعي',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          trailing: PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, size: 20, color: scheme.onSurfaceVariant),
            onSelected: (v) {
              if (v == 'rename') _renameSectionDialog(context, section);
              if (v == 'delete') _confirmDeleteSection(context, section);
              if (v == 'add_cols') _addColumnsDialog(context, section);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'add_cols', child: Text('إضافة أعمدة فرعية')),
              PopupMenuItem(value: 'rename', child: Text('إعادة تسمية القسم')),
              PopupMenuItem(value: 'delete', child: Text('حذف القسم')),
            ],
          ),
          children: [
            if (section.columns.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
              ),
              // قائمة أعمدة قابلة لإعادة الترتيب بالسحب داخل نفس القسم -
              // shrinkWrap + NeverScrollableScrollPhysics لأنها متداخلة داخل
              // القائمة الخارجية القابلة للتمرير أصلًا
              ReorderableListView.builder(
                // مفتاح تخزين مستقل عن مفتاح ExpansionTile (الذي يخزّن حالة
                // الفتح/الطي كـ bool تحت نفس المعرّف). بدون هذا المفتاح كانت
                // هذه القائمة الداخلية ترث معرّف PageStorage الخاص بالـ
                // ExpansionTile نفسه، فتحاول قراءة إزاحة التمرير (double) من
                // نفس الموضع الذي يخزَّن فيه bool -> crash:
                // "type 'bool' is not a subtype of type 'double?' in type cast"
                key: PageStorageKey('section_cols_${section.id}'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: section.columns.length,
                onReorder: (oldIndex, newIndex) =>
                    controller.reorderColumn(section.id, oldIndex, newIndex),
                itemBuilder: (context, i) =>
                    _columnRow(context, section, section.columns[i], i),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _addColumnsDialog(context, section),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('إضافة أعمدة فرعية'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _columnRow(BuildContext context, TableSection section, TableColumn col, int index) {
    final scheme = Theme.of(context).colorScheme;
    final (typeIcon, typeLabel, typeColor) = switch (col.type) {
      'int' => (Icons.pin_outlined, 'رقم', scheme.primary),
      _ => (Icons.short_text, 'نص', AppColors.accent),
    };
    return Padding(
      // مفتاح فريد إلزامي على العنصر الجذر مباشرةً لكل عمود داخل القائمة
      // القابلة لإعادة الترتيب
      key: ValueKey('col_row_${col.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.drag_indicator, size: 16, color: scheme.outline),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: typeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(typeIcon, size: 14, color: typeColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              col.label,
              style: const TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(typeLabel, style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _renameColumnDialog(context, section, col),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(Icons.edit_outlined, size: 15, color: scheme.onSurfaceVariant),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _confirmDeleteColumn(context, section, col),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.delete_outline, size: 15, color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------- الحوارات -------------------------

  Future<void> _addSectionDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('قسم رئيسي جديد'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textAlign: TextAlign.right,
          decoration: const InputDecoration(hintText: 'مثال: نوع المفاتيح'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await controller.addSection(name);
    }
  }

  Future<void> _renameSectionDialog(BuildContext context, TableSection section) async {
    final ctrl = TextEditingController(text: section.label);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إعادة تسمية القسم'),
        content: TextField(controller: ctrl, autofocus: true, textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await controller.renameSection(section.id, name);
    }
  }

  Future<void> _confirmDeleteSection(BuildContext context, TableSection section) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف القسم'),
        content: Text('سيتم حذف قسم "${section.label}" وكل أعمدته الفرعية من الجدول. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.deleteSection(section.id);
  }

  Future<void> _renameColumnDialog(
      BuildContext context, TableSection section, TableColumn col) async {
    final ctrl = TextEditingController(text: col.label);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إعادة تسمية العمود'),
        content: TextField(controller: ctrl, autofocus: true, textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await controller.renameColumn(section.id, col.id, name);
    }
  }

  Future<void> _confirmDeleteColumn(
      BuildContext context, TableSection section, TableColumn col) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف العمود'),
        content: Text('سيتم حذف عمود "${col.label}" من الجدول. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.deleteColumn(section.id, col.id);
  }

  /// حوار إضافة أعمدة فرعية (1-5) - المحتوى ملفوف بـ SingleChildScrollView
  /// لتفادي أي overflow على الشاشات الصغيرة أو عند ظهور لوحة المفاتيح
  Future<void> _addColumnsDialog(BuildContext context, TableSection section) async {
    final ctrl = TextEditingController();
    int count = 1;
    String type = 'int';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          title: Text('إضافة أعمدة إلى "${section.label}"', style: const TextStyle(fontSize: 16)),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    textAlign: TextAlign.right,
                    decoration: const InputDecoration(
                      labelText: 'اسم العمود',
                      hintText: 'مثال: قياس',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'عدد الأعمدة  •  ${count == 1 ? "بنفس الاسم" : "تُرقَّم تلقائيًا 1-$count"}',
                      style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: count > 1 ? () => setLocalState(() => count--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$count',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: count < 5 ? () => setLocalState(() => count++) : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('نوع البيانات',
                        style: TextStyle(
                            fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('رقم'),
                        avatar: const Icon(Icons.pin_outlined, size: 16),
                        selected: type == 'int',
                        onSelected: (_) => setLocalState(() => type = 'int'),
                      ),
                      ChoiceChip(
                        label: const Text('نص'),
                        avatar: const Icon(Icons.short_text, size: 16),
                        selected: type == 'text',
                        onSelected: (_) => setLocalState(() => type = 'text'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );

    if (result == true && ctrl.text.trim().isNotEmpty) {
      await controller.addColumns(
        section.id,
        baseLabel: ctrl.text,
        count: count,
        type: type,
      );
    }
  }

  Future<void> confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('استعادة الهيكل الافتراضي'),
        content: const Text(
            'سيتم التراجع عن كل التعديلات على الأقسام والأعمدة والعودة لهيكل الجدول '
            'الأصلي (المطابق لملف الإكسل الأصلي). الأعمدة المخصّصة التي أضفتها ستُحذف من '
            'العرض. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.resetToDefault();
  }
}
