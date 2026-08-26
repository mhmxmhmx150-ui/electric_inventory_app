import 'package:flutter/material.dart';

/// انتقال موحّد وسلس بين الشاشات (تلاشي + انزلاق خفيف لأعلى) بدل الانتقال
/// الافتراضي المفاجئ. مدة قصيرة عمدًا (260ms) حتى يبقى التطبيق سريع الاستجابة
/// وليس بطيئًا أو "ثقيلًا" في التنقل.
Route<T> smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
}
