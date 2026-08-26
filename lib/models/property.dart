/// نموذج بيانات "العمارة / الشقة" - رأس كشف الجرد
class Property {
  int? id;
  String name; // الاسم / العمارة
  String inspector; // اسم الفني القائم بالجرد (ميزة إضافية)
  DateTime date; // من تاريخ
  String location; // الموقع (ميزة إضافية)
  String status; // حالة الجرد: جارٍ / مكتمل (ميزة إضافية)
  String? signaturePath; // مسار صورة توقيع الفني (ميزة إضافية)
  DateTime? deletedAt; // سلة المهملات: تاريخ الحذف (null = غير محذوفة)
  String? pointsOverrides; // تخصيص معاملات النقاط لهذه العمارة فقط (JSON، null = استخدام الإعدادات العامة)

  Property({
    this.id,
    required this.name,
    this.inspector = '',
    required this.date,
    this.location = '',
    this.status = 'جارٍ',
    this.signaturePath,
    this.deletedAt,
    this.pointsOverrides,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'inspector': inspector,
      'date': date.toIso8601String(),
      'location': location,
      'status': status,
      'signaturePath': signaturePath,
      'deletedAt': deletedAt?.toIso8601String(),
      'pointsOverrides': pointsOverrides,
    };
  }

  factory Property.fromMap(Map<String, dynamic> map) {
    return Property(
      id: map['id'] as int?,
      name: map['name'] ?? '',
      inspector: map['inspector'] ?? '',
      date: DateTime.tryParse(map['date'] ?? '') ?? DateTime.now(),
      location: map['location'] ?? '',
      status: map['status'] ?? 'جارٍ',
      signaturePath: map['signaturePath'],
      deletedAt: map['deletedAt'] != null ? DateTime.tryParse(map['deletedAt']) : null,
      pointsOverrides: map['pointsOverrides'],
    );
  }
}
