import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../db/database_helper.dart';
import '../models/table_schema.dart';

const String kTableSchemaSettingKey = 'table_schema_v1';
const _uuid = Uuid();

/// يدير حالة "هيكل الجدول" (الأقسام والأعمدة) بشكل خفيف ومركزي:
/// - يُحمَّل مرة واحدة ويُحفَظ في قاعدة البيانات (جدول settings) كنص JSON.
/// - كل تعديل (إضافة/تعديل/حذف) يستدعي notifyListeners() فقط، فتُعاد بناء
///   رؤوس الجدول والأعمدة المتأثرة حصرًا (عبر AnimatedBuilder في الشاشة)
///   دون إعادة تحميل صفوف البيانات من القاعدة أو إعادة بناء الجدول كاملاً.
class TableSchemaController extends ChangeNotifier {
  TableSchema schema;

  TableSchemaController(this.schema);

  static Future<TableSchemaController> load() async {
    final raw = await DatabaseHelper.instance.getSetting(kTableSchemaSettingKey);
    if (raw == null || raw.isEmpty) {
      return TableSchemaController(TableSchema.buildDefault());
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final schema = TableSchema.fromJson(json);
      // نُصلح أي هيكل محفوظ مسبقًا على الجهاز بأنواع أعمدة قديمة (مثلاً
      // 'text' أو 'bool' لحقل أصبح الآن 'int' في الكود) حتى يعمل أي تعديل
      // مستقبلي على RoomInventory.dataFieldTypes فورًا مع كل تركيبة تطبيق
      // سبق تشغيلها، لا فقط مع التثبيت الطازج. نحفظ النتيجة إن تغيّر شيء حتى
      // لا يتكرر هذا الإصلاح من الصفر في كل مرة.
      final changed = schema.resyncLegacyTypes();
      final controller = TableSchemaController(schema);
      if (changed) {
        await controller._persist();
      }
      return controller;
    } catch (_) {
      return TableSchemaController(TableSchema.buildDefault());
    }
  }

  Future<void> _persist() async {
    await DatabaseHelper.instance
        .setSetting(kTableSchemaSettingKey, jsonEncode(schema.toJson()));
  }

  Future<void> _commit() async {
    notifyListeners();
    await _persist();
  }

  // ------------------------- أقسام -------------------------

  Future<void> addSection(String label) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    schema.sections.add(TableSection(
      id: 'custom_${_uuid.v4()}',
      label: trimmed,
      columns: [],
    ));
    await _commit();
  }

  Future<void> renameSection(String sectionId, String newLabel) async {
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty) return;
    final section = schema.sections.where((s) => s.id == sectionId).firstOrNull;
    if (section == null) return;
    section.label = trimmed;
    await _commit();
  }

  Future<void> deleteSection(String sectionId) async {
    schema.sections.removeWhere((s) => s.id == sectionId);
    await _commit();
  }

  Future<void> reorderSection(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final section = schema.sections.removeAt(oldIndex);
    schema.sections.insert(newIndex, section);
    await _commit();
  }

  // ------------------------- أعمدة -------------------------

  /// يضيف من 1 إلى 5 أعمدة فرعية دفعة واحدة داخل قسم معيّن.
  Future<void> addColumns(
    String sectionId, {
    required String baseLabel,
    required int count,
    required String type,
  }) async {
    final section = schema.sections.where((s) => s.id == sectionId).firstOrNull;
    if (section == null) return;
    final trimmed = baseLabel.trim();
    if (trimmed.isEmpty) return;
    final safeCount = count.clamp(1, 5);
    for (var i = 0; i < safeCount; i++) {
      section.columns.add(TableColumn(
        id: 'custom_${_uuid.v4()}',
        label: safeCount == 1 ? trimmed : '$trimmed ${i + 1}',
        type: type,
        legacyIndex: null,
        flex: type == 'text' ? 1.4 : 0.8,
      ));
    }
    await _commit();
  }

  Future<void> renameColumn(String sectionId, String columnId, String newLabel) async {
    final trimmed = newLabel.trim();
    if (trimmed.isEmpty) return;
    final section = schema.sections.where((s) => s.id == sectionId).firstOrNull;
    if (section == null) return;
    final col = section.columns.where((c) => c.id == columnId).firstOrNull;
    if (col == null) return;
    col.label = trimmed;
    await _commit();
  }

  Future<void> deleteColumn(String sectionId, String columnId) async {
    final section = schema.sections.where((s) => s.id == sectionId).firstOrNull;
    if (section == null) return;
    section.columns.removeWhere((c) => c.id == columnId);
    await _commit();
  }

  /// يعيد ترتيب الأعمدة داخل نفس القسم (سحب وإفلات)
  Future<void> reorderColumn(String sectionId, int oldIndex, int newIndex) async {
    final section = schema.sections.where((s) => s.id == sectionId).firstOrNull;
    if (section == null) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex < 0 ||
        oldIndex >= section.columns.length ||
        newIndex < 0 ||
        newIndex >= section.columns.length) {
      return;
    }
    final col = section.columns.removeAt(oldIndex);
    section.columns.insert(newIndex, col);
    await _commit();
  }

  Future<void> resetToDefault() async {
    schema = TableSchema.buildDefault();
    await _commit();
  }
}

extension _FirstOrNullExt<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
