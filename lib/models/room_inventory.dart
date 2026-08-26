import 'dart:convert';

/// نموذج بيانات "صف" واحد داخل جدول الجرد
/// كل حقل هنا يقابل عمودًا موجودًا في ملف الإكسل الأصلي (كشف حصر الكميات الكهربائية)
class RoomInventory {
  int? id;
  int propertyId; // مرتبط بالعمارة/الشقة
  int rowOrder; // رقم الصف (م) - لإعادة الترتيب

  String roomName; // الغرفة

  // نوع المفاتيح (عدد المفاتيح حسب النوع 1-4 مفاتيح)
  int switch1;
  int switch2;
  int switch3;
  int switch4;

  int heater; // سخان
  int shower; // دش
  int phone; // تلفون

  // مأخذ
  int socketElectricity; // مأخذ - كهرباء
  int socketPower; // مأخذ - طاقة

  // قابس
  int plugElectricity; // قابس - كهرباء
  int plugPower; // قابس - طاقة

  int sahari; // سهاري
  int najaf; // نجف
  int spotLight; // سبوت لايت
  int hidden; // مخفي
  int fans; // مراوح

  // قواطع (بالأمبير)
  int breaker15;
  int breaker20;
  int breaker30;
  int breaker50;
  int breakerSub; // فرعي
  int breakerMain; // رئيسي
  int phase3; // 3 فاز

  int speaker; // سماعة
  int fuse; // فيوز عظم
  int floatSwitch; // عوامة

  int feeds; // تغذيات (بالمتر)
  String notes; // ملاحظات

  String? photoPath; // ميزة إضافية: صورة توثيقية للغرفة
  DateTime? deletedAt; // سلة المهملات: تاريخ الحذف (null = غير محذوف)

  /// قيم الأعمدة المخصّصة التي يضيفها المستخدم ديناميكيًا من الشريط الجانبي
  /// (مفتاح كل قيمة هو TableColumn.id الخاص بالعمود المخصّص)
  Map<String, dynamic> customData;

  RoomInventory({
    this.id,
    required this.propertyId,
    required this.rowOrder,
    this.roomName = '',
    this.switch1 = 0,
    this.switch2 = 0,
    this.switch3 = 0,
    this.switch4 = 0,
    this.heater = 0,
    this.shower = 0,
    this.phone = 0,
    this.socketElectricity = 0,
    this.socketPower = 0,
    this.plugElectricity = 0,
    this.plugPower = 0,
    this.sahari = 0,
    this.najaf = 0,
    this.spotLight = 0,
    this.hidden = 0,
    this.fans = 0,
    this.breaker15 = 0,
    this.breaker20 = 0,
    this.breaker30 = 0,
    this.breaker50 = 0,
    this.breakerSub = 0,
    this.breakerMain = 0,
    this.phase3 = 0,
    this.speaker = 0,
    this.fuse = 0,
    this.floatSwitch = 0,
    this.feeds = 0,
    this.notes = '',
    this.photoPath,
    this.deletedAt,
    Map<String, dynamic>? customData,
  }) : customData = customData ?? {};

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'propertyId': propertyId,
      'rowOrder': rowOrder,
      'roomName': roomName,
      'switch1': switch1,
      'switch2': switch2,
      'switch3': switch3,
      'switch4': switch4,
      'heater': heater,
      'shower': shower,
      'phone': phone,
      'socketElectricity': socketElectricity,
      'socketPower': socketPower,
      'plugElectricity': plugElectricity,
      'plugPower': plugPower,
      'sahari': sahari,
      'najaf': najaf,
      'spotLight': spotLight,
      'hidden': hidden,
      'fans': fans,
      'breaker15': breaker15,
      'breaker20': breaker20,
      'breaker30': breaker30,
      'breaker50': breaker50,
      'breakerSub': breakerSub,
      'breakerMain': breakerMain,
      'phase3': phase3,
      'speaker': speaker,
      'fuse': fuse,
      'floatSwitch': floatSwitch,
      'feeds': feeds,
      'notes': notes,
      'photoPath': photoPath,
      'deletedAt': deletedAt?.toIso8601String(),
      'customData': jsonEncode(customData),
    };
  }

  factory RoomInventory.fromMap(Map<String, dynamic> map) {
    return RoomInventory(
      id: map['id'] as int?,
      propertyId: map['propertyId'] as int,
      rowOrder: map['rowOrder'] as int,
      roomName: map['roomName'] ?? '',
      switch1: map['switch1'] ?? 0,
      switch2: map['switch2'] ?? 0,
      switch3: map['switch3'] ?? 0,
      switch4: map['switch4'] ?? 0,
      heater: map['heater'] ?? 0,
      shower: map['shower'] ?? 0,
      phone: map['phone'] ?? 0,
      socketElectricity: map['socketElectricity'] ?? 0,
      socketPower: map['socketPower'] ?? 0,
      plugElectricity: map['plugElectricity'] ?? 0,
      plugPower: map['plugPower'] ?? 0,
      sahari: map['sahari'] ?? 0,
      najaf: map['najaf'] ?? 0,
      spotLight: map['spotLight'] ?? 0,
      hidden: map['hidden'] ?? 0,
      fans: map['fans'] ?? 0,
      breaker15: map['breaker15'] ?? 0,
      breaker20: map['breaker20'] ?? 0,
      breaker30: map['breaker30'] ?? 0,
      breaker50: map['breaker50'] ?? 0,
      breakerSub: map['breakerSub'] ?? 0,
      breakerMain: map['breakerMain'] ?? 0,
      phase3: map['phase3'] ?? 0,
      speaker: map['speaker'] ?? 0,
      fuse: map['fuse'] ?? 0,
      floatSwitch: map['floatSwitch'] ?? 0,
      // العمود مُخزَّن فعليًا بنوع TEXT في قاعدة البيانات (لأنه كان نصًا حرًا
      // سابقًا) فتُحوّله SQLite دائمًا إلى نص عند التخزين رغم أننا نمرر رقمًا؛
      // لذا نقرأه هنا بأمان مهما كان شكله الفعلي (رقم أو نص رقمي أو نص حر
      // قديم من قبل هذا التحديث) بدل الافتراض المباشر أنه int.
      feeds: int.tryParse(map['feeds']?.toString() ?? '') ?? 0,
      notes: map['notes'] ?? '',
      photoPath: map['photoPath'],
      deletedAt: map['deletedAt'] != null ? DateTime.tryParse(map['deletedAt']) : null,
      customData: _decodeCustomData(map['customData']),
    );
  }

  static Map<String, dynamic> _decodeCustomData(dynamic raw) {
    if (raw == null) return {};
    if (raw is! String || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {};
    } catch (_) {
      return {};
    }
  }

  // ----------------------------------------------------------------------
  // وصول عام للأعمدة المخصّصة الديناميكية (تُضاف من الشريط الجانبي)
  // ----------------------------------------------------------------------

  dynamic getCustomValue(String columnId) => customData[columnId];

  void setCustomValue(String columnId, dynamic value) {
    customData[columnId] = value;
  }

  /// يحول الصف إلى قائمة نصوص جاهزة للطباعة/الإكسل بنفس ترتيب أعمدة الملف الأصلي
  List<String> toPrintRow(int displayIndex) {
    String n(int v) => v == 0 ? '-' : v.toString();
    return [
      displayIndex.toString(),
      roomName,
      n(switch1),
      n(switch2),
      n(switch3),
      n(switch4),
      n(heater),
      n(shower),
      n(phone),
      n(socketElectricity),
      n(socketPower),
      n(plugElectricity),
      n(plugPower),
      n(sahari),
      n(najaf),
      n(spotLight),
      n(hidden),
      n(fans),
      n(breaker15),
      n(breaker20),
      n(breaker30),
      n(breaker50),
      n(breakerSub),
      n(breakerMain),
      n(phase3),
      n(speaker),
      n(fuse),
      n(floatSwitch),
      n(feeds),
      notes,
    ];
  }

  // ----------------------------------------------------------------------
  // وصول عام بالفهرس (Index) للحقول الـ 28 عدا "م" و"الغرفة" - يُستخدم في
  // شاشة الجدول التفاعلي (Grid) لبناء الأعمدة ديناميكيًا بنفس ترتيب
  // InventoryColumns.subHeaders (من الفهرس 2 وحتى النهاية)
  // ----------------------------------------------------------------------

  /// نوع كل حقل: 'int' لحقول الأعداد، 'text' للنصوص
  static const List<String> dataFieldTypes = [
    'int', 'int', 'int', 'int', // مفاتيح 1 2 3 4
    'int', 'int', 'int', // سخان دش تلفون
    'int', 'int', // مأخذ كهرباء/طاقة
    'int', 'int', // قابس كهرباء/طاقة
    'int', 'int', 'int', 'int', 'int', // سهاري نجف سبوت مخفي مراوح
    'int', 'int', 'int', 'int', 'int', 'int', // قواطع 15 20 30 50 فرعي رئيسي
    'int', // 3 فاز
    'int', 'int', 'int', // سماعة فيوز عوامة
    'int', // تغذيات (بالمتر) - رقمي حتى يدخل ضمن نظام النقاط مثل أي عمود آخر
    'text', // ملاحظات
  ];

  dynamic getValue(int i) {
    switch (i) {
      case 0: return switch1;
      case 1: return switch2;
      case 2: return switch3;
      case 3: return switch4;
      case 4: return heater;
      case 5: return shower;
      case 6: return phone;
      case 7: return socketElectricity;
      case 8: return socketPower;
      case 9: return plugElectricity;
      case 10: return plugPower;
      case 11: return sahari;
      case 12: return najaf;
      case 13: return spotLight;
      case 14: return hidden;
      case 15: return fans;
      case 16: return breaker15;
      case 17: return breaker20;
      case 18: return breaker30;
      case 19: return breaker50;
      case 20: return breakerSub;
      case 21: return breakerMain;
      case 22: return phase3;
      case 23: return speaker;
      case 24: return fuse;
      case 25: return floatSwitch;
      case 26: return feeds;
      case 27: return notes;
      default: return null;
    }
  }

  void setIntValue(int i, int v) {
    switch (i) {
      case 0: switch1 = v; break;
      case 1: switch2 = v; break;
      case 2: switch3 = v; break;
      case 3: switch4 = v; break;
      case 4: heater = v; break;
      case 5: shower = v; break;
      case 6: phone = v; break;
      case 7: socketElectricity = v; break;
      case 8: socketPower = v; break;
      case 9: plugElectricity = v; break;
      case 10: plugPower = v; break;
      case 11: sahari = v; break;
      case 12: najaf = v; break;
      case 13: spotLight = v; break;
      case 14: hidden = v; break;
      case 15: fans = v; break;
      case 16: breaker15 = v; break;
      case 17: breaker20 = v; break;
      case 18: breaker30 = v; break;
      case 19: breaker50 = v; break;
      case 20: breakerSub = v; break;
      case 21: breakerMain = v; break;
      case 22: phase3 = v; break;
      case 23: speaker = v; break;
      case 24: fuse = v; break;
      case 25: floatSwitch = v; break;
      case 26: feeds = v; break;
    }
  }

  void setTextValue(int i, String v) {
    switch (i) {
      case 27: notes = v; break;
    }
  }

  /// يحسب صف "الإجمالي" لقائمة غرف بنفس ترتيب toPrintRow (30 عمودًا) -
  /// يُستخدم في تصدير PDF و Excel معًا حتى يتطابق الإجمالي المطبوع دائمًا
  static List<String> computeTotals(List<RoomInventory> rooms) {
    final totals = <String>['', 'الإجمالي'];
    for (var i = 0; i < dataFieldTypes.length; i++) {
      final type = dataFieldTypes[i];
      if (type == 'text') {
        totals.add('');
        continue;
      }
      var sum = 0;
      for (final r in rooms) {
        sum += (r.getValue(i) as int? ?? 0);
      }
      totals.add(sum == 0 ? '-' : sum.toString());
    }
    return totals;
  }
}
