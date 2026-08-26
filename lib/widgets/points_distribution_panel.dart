import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/table_schema.dart';
import '../services/points_coefficients_service.dart';
import '../services/table_schema_service.dart';
import '../utils/app_colors.dart';

/// يعرض كل أقسام وأعمدة "هيكل الجدول" الحالية، وأمام كل عمود رقمي/صح-خطأ
/// حقل لإدخال معامل نقاطه. يعمل في نطاقين:
/// - عام (Property = null): يضبط الإعداد الافتراضي لكل العمارات.
/// - عمارة محددة: يعرض القيمة العامة كتلميح، ويسمح بتخصيص قيمة مختلفة لها فقط.
///
/// ============================================================================
/// تشخيص السبب الجذري للانهيار في النسخة السابقة (ولماذا لا يتكرر هنا إطلاقًا)
/// ============================================================================
/// كانت كل بطاقة قسم (ExpansionTile) تحمل `PageStorageKey` بهدف تذكّر حالة
/// الفتح/الطي عند إعادة تدوير عناصر ListView.builder. المشكلة أن Flutter يحسب
/// "عنوان" التخزين لأي عنصر (مثل Scrollable داخلي لأي TextField) بالصعود في
/// شجرة الأصلاف والتوقف عند أول سلف يحمل تحديدًا `PageStorageKey` (وليس أي
/// `Key` عادي - هذا التفصيل غير موثّق بوضوح وهو ما ضلّل الإصلاح السابق الذي
/// اكتفى بإضافة `ValueKey` لحقول النص، وهو مفتاح لا يشارك إطلاقًا في هذا
/// الحساب). بما أن أقرب `PageStorageKey` لأي حقل نص داخل القسم هو مفتاح
/// الـ ExpansionTile نفسه، كانت كل حقول القسم "تتشارك" عنوان تخزين القسم
/// ذاته. القسم يكتب هناك حالة منطقية (bool: مفتوح/مطوي)، وأي حقل نص بداخله
/// يحاول فور فتح القسم قراءة "موضع تمرير النص" (double) من نفس العنوان →
/// `type 'bool' is not a subtype of type 'double?' in type cast`.
///
/// الحل الجذري المطبَّق هنا: عدم استخدام `PageStorageKey` إطلاقًا في هذا
/// الملف بأكمله - لا في القسم ولا في أي عنصر بداخله. بدلًا منه:
/// 1) حالة الفتح/الطي تُدار يدويًا وصراحةً في [_PointsDistributionPanelState]
///    عبر [_expandedSectionIds]، فتبقى صحيحة حتى مع إعادة تدوير عناصر القائمة.
/// 2) كل حقل نص يملك [ScrollController] مستقلًا خاصًا به وحده مع
///    `keepScrollOffset: false`، فلا يلجأ إطلاقًا لآلية PageStorage العامة.
/// بهذا يُغلق مصدر التصادم من جذوره تمامًا، لا معالجة أعراضه فقط.
class PointsDistributionPanel extends StatefulWidget {
  final TableSchemaController schemaController;
  final PointsCoefficientsController pointsController;

  const PointsDistributionPanel({
    super.key,
    required this.schemaController,
    required this.pointsController,
  });

  @override
  State<PointsDistributionPanel> createState() => _PointsDistributionPanelState();
}

/// عناصر التحكم الخاصة بحقل معامل نقاط واحد: كنترولر النص + كنترولر تمرير
/// مستقل بالكامل عن آلية PageStorage العامة (انظر الشرح أعلى الملف).
class _FieldControllers {
  final TextEditingController text;
  final ScrollController scroll;

  _FieldControllers(String initialText)
      : text = TextEditingController(text: initialText),
        scroll = ScrollController(keepScrollOffset: false);

  void dispose() {
    text.dispose();
    scroll.dispose();
  }
}

class _PointsDistributionPanelState extends State<PointsDistributionPanel> {
  /// عناصر تحكم كل الحقول، بمفتاح معرّف العمود - تبقى حيّة طوال عمر اللوحة
  /// حتى لو طُوي القسم الذي يحوي الحقل، فلا يُفقد ما كتبه المستخدم قبل الحفظ.
  final Map<String, _FieldControllers> _fields = {};

  /// معرّفات الأقسام المفتوحة حاليًا - تُدار هنا صراحةً بدل الاعتماد على
  /// PageStorage الهش، فتبقى حالة الفتح/الطي صحيحة ومستقرة دومًا.
  final Set<String> _expandedSectionIds = {};
  bool _expandedInitialized = false;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  _FieldControllers _fieldFor(TableColumn col) {
    return _fields.putIfAbsent(col.id, () {
      final explicit = widget.pointsController.explicitRaw(col.id);
      return _FieldControllers(explicit ?? '');
    });
  }

  /// يحذف عناصر التحكم/الحالة الخاصة بعناصر لم تعد موجودة في الهيكل الحالي
  /// (مثلًا بعد حذف عمود أو قسم من "هيكل الجدول" أثناء فتح هذه الشاشة) - يمنع
  /// أي تسرّب للذاكرة على الجلسات الطويلة.
  void _pruneStaleState(TableSchema schema) {
    final columnIds = schema.allColumns.map((c) => c.id).toSet();
    final staleFieldIds = _fields.keys.where((id) => !columnIds.contains(id)).toList();
    for (final id in staleFieldIds) {
      _fields.remove(id)?.dispose();
    }

    final sectionIds = schema.sections.map((s) => s.id).toSet();
    _expandedSectionIds.removeWhere((id) => !sectionIds.contains(id));
  }

  Future<void> _save(TableColumn col, String text) => widget.pointsController.setValue(col.id, text);

  Future<void> _clearOverride(TableColumn col) async {
    await widget.pointsController.setValue(col.id, null);
    _fields[col.id]?.text.text = '';
  }

  void _toggleSection(String sectionId, bool expanded) {
    setState(() {
      if (expanded) {
        _expandedSectionIds.add(sectionId);
      } else {
        _expandedSectionIds.remove(sectionId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([widget.schemaController, widget.pointsController]),
      builder: (context, _) {
        final schema = widget.schemaController.schema;
        _pruneStaleState(schema);

        final sections =
            schema.sections.where((s) => s.columns.any((c) => c.type != 'text')).toList();

        if (!_expandedInitialized) {
          _expandedInitialized = true;
          if (sections.isNotEmpty) _expandedSectionIds.add(sections.first.id);
        }

        if (sections.isEmpty) {
          return _EmptyState(scheme: scheme);
        }

        return Column(
          children: [
            if (widget.pointsController.isPropertyScope)
              _PropertyScopeBanner(
                onResetAll: () => _confirmClearOverrides(context),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 24),
                itemCount: sections.length,
                itemBuilder: (context, i) {
                  final section = sections[i];
                  return _SectionCard(
                    key: ValueKey('points_section_${section.id}'),
                    section: section,
                    index: i,
                    isExpanded: _expandedSectionIds.contains(section.id),
                    onExpansionChanged: (v) => _toggleSection(section.id, v),
                    rowBuilder: (col) => _CoefficientRow(
                      key: ValueKey('points_row_${col.id}'),
                      col: col,
                      fields: _fieldFor(col),
                      pointsController: widget.pointsController,
                      onSave: (text) => _save(col, text),
                      onClearOverride: () => _clearOverride(col),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmClearOverrides(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إعادة كل المعاملات للإعداد العام'),
        content: const Text('سيتم حذف كل التخصيصات الخاصة بهذه العمارة والعودة لاستخدام '
            'المعاملات العامة المشتركة. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إعادة'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.pointsController.clearAllPropertyOverrides();
      for (final field in _fields.values) {
        field.text.text = '';
      }
      if (mounted) setState(() {});
    }
  }
}

/// حالة "لا توجد أعمدة رقمية بعد".
class _EmptyState extends StatelessWidget {
  final ColorScheme scheme;
  const _EmptyState({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.functions, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text('لا توجد أعمدة رقمية بعد',
                style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('أضف أعمدة من "هيكل الجدول" أولًا لتتمكن من تحديد نقاطها',
                style: TextStyle(color: scheme.outline, fontSize: 12), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// شريط تنبيه أعلى الشاشة عند العمل في نطاق عمارة محدَّدة.
class _PropertyScopeBanner extends StatelessWidget {
  final VoidCallback onResetAll;

  const _PropertyScopeBanner({required this.onResetAll});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: AppColors.pointsAccent.withValues(alpha: 0.09),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.pointsAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'اترك الحقل فارغًا لاستخدام القيمة العامة (تظهر كتلميح رمادي)',
              style: const TextStyle(fontSize: 11.5, color: AppColors.pointsAccent),
            ),
          ),
          TextButton(
            onPressed: onResetAll,
            child: const Text('إعادة الكل للعام', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

/// بطاقة قسم واحد قابلة للطي، تحوي كل الأعمدة الرقمية/صح-خطأ التابعة له.
///
/// ملاحظة: هذا الويدجت لا يستخدم `PageStorageKey` إطلاقًا، وحالة الفتح/الطي
/// ([isExpanded]) قادمة بالكامل من الأب ([PointsDistributionPanel]) - راجع
/// الشرح المفصّل أعلى الملف.
class _SectionCard extends StatelessWidget {
  final TableSection section;
  final int index;
  final bool isExpanded;
  final ValueChanged<bool> onExpansionChanged;
  final Widget Function(TableColumn col) rowBuilder;

  const _SectionCard({
    super.key,
    required this.section,
    required this.index,
    required this.isExpanded,
    required this.onExpansionChanged,
    required this.rowBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final numericCols = section.columns.where((c) => c.type != 'text').toList();
    if (numericCols.isEmpty) return const SizedBox.shrink();

    return Card(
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
          initiallyExpanded: isExpanded,
          onExpansionChanged: onExpansionChanged,
          tilePadding: const EdgeInsets.only(right: 14, left: 6),
          childrenPadding: const EdgeInsets.only(bottom: 10),
          leading: CircleAvatar(
            radius: 14,
            backgroundColor: scheme.primaryContainer,
            child: Text('${index + 1}',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: scheme.onPrimaryContainer)),
          ),
          title: Text(section.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
          subtitle: Text('${numericCols.length} صنف قابل للتنقيط',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
            ),
            for (final col in numericCols) rowBuilder(col),
          ],
        ),
      ),
    );
  }
}

/// صف عمود واحد: عنوانه + حقل إدخال معامل نقاطه.
class _CoefficientRow extends StatelessWidget {
  final TableColumn col;
  final _FieldControllers fields;
  final PointsCoefficientsController pointsController;
  final ValueChanged<String> onSave;
  final VoidCallback onClearOverride;

  const _CoefficientRow({
    super.key,
    required this.col,
    required this.fields,
    required this.pointsController,
    required this.onSave,
    required this.onClearOverride,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final globalHint = pointsController.globalHintFor(col.id);
    final hasOverride =
        pointsController.isPropertyScope && pointsController.explicitRaw(col.id) != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Row(
        children: [
          Icon(
            Icons.pin_outlined,
            size: 15,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(col.label, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis),
          ),
          if (hasOverride)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onClearOverride,
                child: Icon(Icons.close, size: 14, color: scheme.error),
              ),
            ),
          SizedBox(
            width: 74,
            child: TextField(
              controller: fields.text,
              // كنترولر تمرير مستقل خاص بهذا الحقل وحده (بدل ترك Flutter
              // يلجأ لآلية PageStorage العامة) - يقطع الطريق نهائيًا على أي
              // تصادم بين الحقول (انظر الشرح المفصّل أعلى الملف).
              scrollController: fields.scroll,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              style: TextStyle(
                fontSize: 13,
                fontWeight: hasOverride ? FontWeight.bold : FontWeight.normal,
                color: hasOverride ? scheme.primary : null,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: (globalHint != null && globalHint != '0') ? globalHint : '0',
                contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              onSubmitted: onSave,
              onTapOutside: (_) => onSave(fields.text.text),
            ),
          ),
        ],
      ),
    );
  }
}
