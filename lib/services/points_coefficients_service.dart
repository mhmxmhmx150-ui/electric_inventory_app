import 'dart:convert';
import 'package:flutter/foundation.dart';

import '../db/database_helper.dart';

const String kPointsGlobalSettingKey = 'points_coefficients_global_v1';

/// يدير "معاملات النقاط" لكل عمود: قيمة عامة افتراضية مشتركة بين كل
/// العمارات، مع إمكانية تخصيص قيمة مختلفة لعمارة معيّنة فقط (تُخزَّن في
/// عمود pointsOverrides الخاص بها).
///
/// ملاحظة تصميم مهمة: كل القيم تُخزَّن وتُعالَج داخليًا كنصوص خام (String)
/// وليس كأرقام (double) مباشرة. هذا يمنع نهائيًا أي احتمال لخطأ تحويل نوع
/// (type cast) عند قراءة بيانات قديمة أو غير متوقعة من قاعدة البيانات - أي
/// قيمة (رقم، نص، حتى قيمة غير متوقعة) تتحول بأمان تام عبر .toString()، ولا
/// يُحوَّل النص إلى رقم فعلي إلا في اللحظة الأخيرة عند الحساب الفعلي، وحتى
/// حينها عبر double.tryParse الآمن الذي لا يرمي أي استثناء مطلقًا.
class PointsCoefficientsController extends ChangeNotifier {
  /// null = هذا النطاق هو الإعدادات العامة نفسها
  final int? propertyId;

  /// القيم الفعلية لهذا النطاق (عام أو تخصيص عمارة) - نصوص خام كما كتبها المستخدم
  Map<String, String> _values;

  /// نسخة مرجعية من الإعدادات العامة - تُستخدم فقط في نطاق تخصيص عمارة
  /// لعرض القيمة الموروثة كـ hint، فارغة عند العمل في النطاق العام نفسه
  final Map<String, String> globalReference;

  PointsCoefficientsController._(this.propertyId, this._values, this.globalReference);

  bool get isPropertyScope => propertyId != null;

  static Future<PointsCoefficientsController> loadGlobal() async {
    final raw = await DatabaseHelper.instance.getSetting(kPointsGlobalSettingKey);
    return PointsCoefficientsController._(null, _decode(raw), {});
  }

  static Future<PointsCoefficientsController> loadForProperty(int propertyId) async {
    final globalRaw = await DatabaseHelper.instance.getSetting(kPointsGlobalSettingKey);
    final global = _decode(globalRaw);
    Map<String, String> overrides = {};
    try {
      final property = await DatabaseHelper.instance.getProperty(propertyId);
      overrides = _decode(property?.pointsOverrides);
    } catch (_) {
      overrides = {};
    }
    return PointsCoefficientsController._(propertyId, overrides, global);
  }

  /// النص الخام المخصَّص صراحةً لهذا النطاق فقط (بدون توريث) - null يعني
  /// أن هذا العمود غير مخصَّص هنا (يرث من العام إن كان في نطاق عمارة)
  String? explicitRaw(String columnId) {
    final v = _values[columnId];
    return (v == null || v.isEmpty) ? null : v;
  }

  /// النص العام الموروث (يُعرض كـ hint في نطاق تخصيص العمارة فقط)
  String? globalHintFor(String columnId) {
    if (!isPropertyScope) return null;
    final v = globalReference[columnId];
    return (v == null || v.isEmpty) ? null : v;
  }

  /// القيمة الرقمية الفعلية المطبَّقة فعليًا لهذا العمود - آمنة تمامًا مهما
  /// كان محتوى النص (تُرجع 0 لأي نص غير صالح بدل رمي استثناء)
  double effective(String columnId) {
    final raw = explicitRaw(columnId) ?? (isPropertyScope ? globalReference[columnId] : null);
    if (raw == null) return 0;
    return double.tryParse(raw) ?? 0;
  }

  Future<void> setValue(String columnId, String? rawText) async {
    final trimmed = rawText?.trim() ?? '';
    final parsed = double.tryParse(trimmed);
    if (trimmed.isEmpty || parsed == null || parsed == 0) {
      _values.remove(columnId);
    } else {
      _values[columnId] = trimmed;
    }
    notifyListeners();
    await _persist();
  }

  /// يمسح كل تخصيصات هذه العمارة ويعيدها للاعتماد الكامل على الإعدادات العامة
  Future<void> clearAllPropertyOverrides() async {
    if (!isPropertyScope) return;
    _values = {};
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final json = _values.isEmpty ? null : jsonEncode(_values);
    if (isPropertyScope) {
      await DatabaseHelper.instance.setPropertyPointsOverride(propertyId!, json);
    } else {
      await DatabaseHelper.instance.setSetting(kPointsGlobalSettingKey, json ?? '{}');
    }
  }

  /// يحوّل أي JSON مخزَّن مسبقًا (بأي شكل كان: أرقام، نصوص، أو حتى قيم غير
  /// متوقعة من نسخ قديمة) إلى خريطة نصوص آمنة تمامًا - لا يرمي استثناء إطلاقًا
  static Map<String, String> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, String>{};
      decoded.forEach((key, value) {
        if (key is! String) return;
        if (value == null) return;
        // .toString() يعمل بأمان مهما كان نوع value الفعلي (int/double/bool/String)
        final text = value.toString();
        if (text.isNotEmpty && text != 'null') result[key] = text;
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  /// يحمّل خريطة "المعاملات الفعّالة" الجاهزة للاستخدام في الحساب (كأرقام
  /// فعلية Map<String,double>) لعمارة معيّنة مباشرة - يُستخدم من شاشة الجدول
  /// عند الضغط على "حسب النقاط" أو عند مشاركة كشف النقاط
  static Future<Map<String, double>> loadEffectiveForProperty(int propertyId) async {
    final ctrl = await loadForProperty(propertyId);
    final merged = <String, double>{};
    ctrl.globalReference.forEach((k, v) {
      final n = double.tryParse(v);
      if (n != null && n != 0) merged[k] = n;
    });
    ctrl._values.forEach((k, v) {
      final n = double.tryParse(v);
      if (n != null && n != 0) {
        merged[k] = n;
      } else {
        merged.remove(k);
      }
    });
    return merged;
  }
}
