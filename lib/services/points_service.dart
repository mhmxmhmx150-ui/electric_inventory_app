import '../models/room_inventory.dart';
import '../models/table_schema.dart';

/// نتيجة حساب النقاط: تفصيل مساهمة كل عمود قياسي (ثابت) + الإجمالي الكلي
/// (يشمل مساهمة الأعمدة المخصّصة أيضًا حتى لو لم يكن لها عمود مطبوع مستقل)
class PointsBreakdown {
  /// قائمة بنفس طول وترتيب RoomInventory.computeTotals (30 خلية) تحوي نص
  /// مساهمة كل عمود من الأعمدة القياسية الثابتة، جاهزة للطباعة مباشرة
  final List<String> legacyRow;

  /// الإجمالي الكلي لكل نقاط العمارة (يشمل القياسية + المخصّصة)
  final double grandTotal;

  const PointsBreakdown({required this.legacyRow, required this.grandTotal});
}

class PointsService {
  /// يحسب مساهمة كل عمود (كمية العمود مجموعة عبر كل الغرف × معامله) والإجمالي
  /// الكلي. [coefficients] خريطة معرّف العمود -> المعامل (معامل صفر أو غير
  /// موجود = العمود لا يُحتسب ضمن النقاط إطلاقًا).
  static PointsBreakdown compute({
    required List<RoomInventory> rooms,
    required Map<String, double> coefficients,
  }) {
    final row = <String>['', 'مجموع النقاط'];
    double grandTotal = 0;

    for (var i = 0; i < RoomInventory.dataFieldTypes.length; i++) {
      final type = RoomInventory.dataFieldTypes[i];
      final coeff = coefficients['legacy_$i'] ?? 0;
      if (type == 'text' || coeff == 0) {
        row.add('');
        continue;
      }
      var sum = 0;
      for (final r in rooms) {
        sum += (r.getValue(i) as int? ?? 0);
      }
      final points = sum * coeff;
      grandTotal += points;
      row.add(points == 0 ? '' : _fmt(points));
    }

    return PointsBreakdown(legacyRow: row, grandTotal: grandTotal);
  }

  /// نفس الحساب لكن على مستوى عمود واحد بعينه (ثابت أو مخصّص) - يُستخدم من
  /// شاشة الجدول التفاعلي لعرض مساهمة كل عمود ظاهر حاليًا مهما كان مصدره
  static double columnContribution({
    required List<RoomInventory> rooms,
    required TableColumn column,
    required Map<String, double> coefficients,
  }) {
    final coeff = coefficients[column.id] ?? 0;
    if (coeff == 0 || column.type == 'text') return 0;
    var sum = 0;
    for (final r in rooms) {
      final v = column.legacyIndex != null
          ? r.getValue(column.legacyIndex!)
          : r.getCustomValue(column.id);
      sum += (v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0);
    }
    return sum * coeff;
  }

  /// الإجمالي الكلي لكل الأعمدة الظاهرة حاليًا (قياسية + مخصّصة) - نفس القيمة
  /// المعروضة في شاشة الجدول عند تفعيل "حسب النقاط"
  static double grandTotalForColumns({
    required List<RoomInventory> rooms,
    required List<TableColumn> columns,
    required Map<String, double> coefficients,
  }) {
    var total = 0.0;
    for (final col in columns) {
      total += columnContribution(rooms: rooms, column: col, coefficients: coefficients);
    }
    return total;
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
