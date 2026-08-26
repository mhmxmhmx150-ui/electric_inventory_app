import '../utils/inventory_columns.dart';
import 'room_inventory.dart';

/// عمود واحد داخل قسم من أقسام الجدول.
/// إذا كان [legacyIndex] غير فارغ فهذا يعني أن العمود مرتبط بحقل ثابت أصلي
/// موجود في RoomInventory (نفس أعمدة ملف الإكسل الأصلي)، وإلا فهو عمود
/// "مخصّص" أضافه المستخدم من الشريط الجانبي وتُخزَّن قيمته داخل
/// RoomInventory.customData بمفتاح [id].
class TableColumn {
  final String id;
  String label;
  String type; // 'int' | 'text'
  final int? legacyIndex;
  double flex;

  TableColumn({
    required this.id,
    required this.label,
    required this.type,
    this.legacyIndex,
    this.flex = 0.8,
  });

  bool get isCustom => legacyIndex == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'type': type,
        'legacyIndex': legacyIndex,
        'flex': flex,
      };

  factory TableColumn.fromJson(Map<String, dynamic> json) => TableColumn(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        type: (json['type'] is String) ? json['type'] as String : 'text',
        legacyIndex: (json['legacyIndex'] is int) ? json['legacyIndex'] as int : null,
        flex: (json['flex'] is num) ? (json['flex'] as num).toDouble() : 0.8,
      );
}

/// قسم رئيسي (رأس مدمج) يحوي مجموعة أعمدة فرعية.
class TableSection {
  final String id;
  String label;
  List<TableColumn> columns;

  TableSection({
    required this.id,
    required this.label,
    required this.columns,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'columns': columns.map((c) => c.toJson()).toList(),
      };

  factory TableSection.fromJson(Map<String, dynamic> json) => TableSection(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        columns: (json['columns'] is List)
            ? (json['columns'] as List)
                .whereType<Map>()
                .map((c) => TableColumn.fromJson(Map<String, dynamic>.from(c)))
                .toList()
            : <TableColumn>[],
      );
}

/// هيكل الجدول الكامل: قائمة أقسام مرتبة، تُبنى افتراضيًا من نفس أعمدة
/// الملف الأصلي (InventoryColumns) ويمكن للمستخدم بعدها تعديلها بحرّية
/// (إعادة تسمية / حذف / إضافة أقسام وأعمدة) من الشريط الجانبي.
class TableSchema {
  List<TableSection> sections;

  TableSchema({required this.sections});

  List<TableColumn> get allColumns =>
      sections.expand((s) => s.columns).toList(growable: false);

  /// يعيد مزامنة نوع كل عمود "قياسي" (المرتبط بحقل ثابت أصلي عبر legacyIndex)
  /// مع RoomInventory.dataFieldTypes الحالي في الكود.
  /// السبب: هيكل الجدول يُحفَظ كنص JSON في قاعدة بيانات الجهاز أول مرة يعمل
  /// فيها التطبيق، وأي تشغيل لاحق يقرأ هذا الـ JSON المحفوظ مباشرة (عبر
  /// fromJson) بدل إعادة بناء الهيكل من buildDefault() - فإذا غيّرنا لاحقًا
  /// نوع حقل قياسي في الكود (مثلاً من 'text' إلى 'int')، يبقى الهيكل المحفوظ
  /// على الجهاز عند نوعه القديم إلى الأبد ولا يتحدّث تلقائيًا أبدًا، رغم أن
  /// نسخة عارية طازجة من التطبيق كانت ستُظهره صحيحًا فورًا.
  /// هذه الدالة تصلح ذلك: تُستدعى بعد كل تحميل من القاعدة، وتفرض دائمًا نوع
  /// كل عمود قياسي ليطابق التعريف الحالي في الكود - بغض النظر عمّا كان محفوظًا
  /// سابقًا. لا تمسّ الأعمدة المخصّصة (legacyIndex == null) التي اختار
  /// المستخدم نوعها بنفسه من الشريط الجانبي.
  bool resyncLegacyTypes() {
    final types = RoomInventory.dataFieldTypes;
    var changed = false;
    for (final col in allColumns) {
      final idx = col.legacyIndex;
      if (idx != null && idx >= 0 && idx < types.length && col.type != types[idx]) {
        col.type = types[idx];
        changed = true;
      }
    }
    return changed;
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'sections': sections.map((s) => s.toJson()).toList(),
      };

  factory TableSchema.fromJson(Map<String, dynamic> json) => TableSchema(
        sections: (json['sections'] is List)
            ? (json['sections'] as List)
                .whereType<Map>()
                .map((s) => TableSection.fromJson(Map<String, dynamic>.from(s)))
                .toList()
            : <TableSection>[],
      );

  /// يبني الهيكل الافتراضي بنفس ترتيب وتسمية أعمدة الملف الأصلي تمامًا،
  /// بحيث لا يتغير أي شيء في التطبيق أول مرة يعمل فيها هذا النظام.
  factory TableSchema.buildDefault() {
    final groupHeaders = InventoryColumns.groupHeaders.sublist(2);
    final groupSpans = InventoryColumns.groupSpans.sublist(2);
    final subHeaders = InventoryColumns.subHeaders.sublist(2);
    final flex = InventoryColumns.columnFlex.sublist(2);
    final types = RoomInventory.dataFieldTypes;

    final sections = <TableSection>[];
    var legacyCursor = 0;
    for (var i = 0; i < groupHeaders.length; i++) {
      final span = groupSpans[i];
      final cols = <TableColumn>[];
      for (var j = 0; j < span; j++) {
        final k = legacyCursor + j;
        cols.add(TableColumn(
          id: 'legacy_$k',
          label: subHeaders[k],
          type: types[k],
          legacyIndex: k,
          flex: flex[k],
        ));
      }
      sections.add(TableSection(
        id: 'section_legacy_$i',
        label: groupHeaders[i],
        columns: cols,
      ));
      legacyCursor += span;
    }
    return TableSchema(sections: sections);
  }
}
