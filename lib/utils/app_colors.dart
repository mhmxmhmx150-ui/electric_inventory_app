import 'package:flutter/material.dart';

/// نظام الألوان الموحّد للتطبيق (Design System / Design Tokens).
///
/// كل شاشة في التطبيق يجب أن تستخدم هذه الثوابت (مباشرة، أو عبر
/// [ColorScheme] المبني منها في main.dart) بدل أي ألوان Material عشوائية
/// (Colors.red / Colors.green ...) حتى تبقى الهوية البصرية متطابقة تمامًا
/// في كل الشاشات والنوافذ المنبثقة.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------
  // الوضع الفاتح (Light Mode) - القيم مطابقة تمامًا لنظام الألوان المعتمد
  // ---------------------------------------------------------------------

  /// أساسي: كحلي نيلي هادئ - إحساس بالثقة والاحترافية
  static const Color primary = Color(0xFF2E4374);

  /// مميّز: كهرماني دافئ - يلمّح لطابع "الكهرباء" دون مبالغة
  static const Color accent = Color(0xFFF5A623);

  /// حالة "مكتمل": أخضر زمردي هادئ (وليس أخضر فاقع تقليدي)
  static const Color success = Color(0xFF10B981);

  /// حالة "جارٍ": برتقالي دافئ
  static const Color inProgress = Color(0xFFFB923C);

  /// تنبيهات فقط: أحمر مطفأ
  static const Color danger = Color(0xFFEF4444);

  /// خلفية عامة للشاشات (خلف البطاقات)
  static const Color background = Color(0xFFF7F8FA);

  /// خلفية البطاقات: أبيض نقي
  static const Color surface = Color(0xFFFFFFFF);

  /// نص أساسي
  static const Color textPrimary = Color(0xFF1F2937);

  /// نص ثانوي
  static const Color textSecondary = Color(0xFF6B7280);

  /// حدود عناصر الجدول/الحقول الفاتحة
  static const Color border = Color(0xFFE2E5EA);

  /// تلوين متبادل خفيف جدًا بين صفوف الجدول (Zebra Striping)
  static const Color zebraStripe = Color(0xFFF7F8FA);

  /// لون تمييزي إضافي خاص بـ"نظام النقاط" الداخلي وحده - يبقى مختلفًا عمدًا
  /// عن باقي ألوان الجدول حتى يتضح فورًا أنه قسم داخلي منفصل عن كشف المواد
  static const Color pointsAccent = Color(0xFF6D5BD0);

  // ---------------------------------------------------------------------
  // الوضع الداكن - نفس الهوية بتباين مريح للعين في الإضاءة المنخفضة
  // ---------------------------------------------------------------------

  static const Color primaryOnDark = Color(0xFF93A5D6);
  static const Color onPrimaryOnDark = Color(0xFF12182B);
  static const Color backgroundDark = Color(0xFF12151C);
  static const Color surfaceDark = Color(0xFF1C212B);
  static const Color textPrimaryDark = Color(0xFFF1F2F4);
  static const Color textSecondaryDark = Color(0xFF9CA3AF);
  static const Color borderDark = Color(0xFF323847);

  /// يرجع لون حالة العمارة (مكتمل/جارٍ) بأمان تام - أي نص غير متوقع يُعامَل
  /// كـ"جارٍ" افتراضيًا بدل رمي استثناء
  static Color statusColor(String status) => status == 'مكتمل' ? success : inProgress;
}
