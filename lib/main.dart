import 'package:flutter/material.dart';

import 'db/database_helper.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'utils/app_colors.dart';

/// مُراقِب المسارات - يسمح للشاشات (مثل الرئيسية) بمعرفة متى عاد المستخدم
/// إليها من شاشة أخرى (مثلًا بعد استعادة نسخة احتياطية) لإعادة التحميل تلقائيًا
final RouteObserver<PageRoute> appRouteObserver = RouteObserver<PageRoute>();

const String kThemeModeSetting = 'theme_mode';

/// مفتاح إعداد "تمت مشاهدة الشاشات الترحيبية" - يُحفظ محليًا حتى لا تظهر
/// الشاشات الترحيبية إلا في أول مرة فقط يفتح فيها المستخدم التطبيق
const String kOnboardingSeenSetting = 'onboarding_seen';

/// يحمل وضع السمة (فاتح/داكن/تلقائي) في كل التطبيق، ويُحفظ اختيار المستخدم
/// محليًا حتى يبقى نفس الاختيار عند إعادة فتح التطبيق
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(ThemeMode.system);

ThemeMode themeModeFromString(String? value) {
  switch (value) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

String themeModeToString(ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return 'light';
    case ThemeMode.dark:
      return 'dark';
    case ThemeMode.system:
      return 'system';
  }
}

/// يغيّر وضع السمة فورًا في كل التطبيق ويحفظه لقاعدة البيانات
Future<void> setAppThemeMode(ThemeMode mode) async {
  themeModeNotifier.value = mode;
  await DatabaseHelper.instance.setSetting(kThemeModeSetting, themeModeToString(mode));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final saved = await DatabaseHelper.instance
      .getSetting(kThemeModeSetting, defaultValue: 'system');
  themeModeNotifier.value = themeModeFromString(saved);

  final onboardingSeen = await DatabaseHelper.instance
      .getSetting(kOnboardingSeenSetting, defaultValue: 'false');
  runApp(ElectricInventoryApp(showOnboarding: onboardingSeen != 'true'));
}

class ElectricInventoryApp extends StatelessWidget {
  final bool showOnboarding;
  const ElectricInventoryApp({super.key, this.showOnboarding = false});

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------------------
    // نظام الألوان (Design System) - مبني بالكامل على lib/utils/app_colors.dart
    // نستخدم fromSeed لتوليد درجات متناغمة تلقائيًا لبقية الأدوار (containers)
    // ثم نضبط الأدوار الأساسية بدقة على القيم المعتمدة تمامًا عبر copyWith.
    // ---------------------------------------------------------------------
    final lightScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: AppColors.textPrimary,
      secondaryContainer: AppColors.accent.withValues(alpha: 0.16),
      onSecondaryContainer: AppColors.textPrimary,
      error: AppColors.danger,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: const Color(0xFFD1D5DB),
      outlineVariant: const Color(0xFFE5E7EB),
    );

    final darkScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.primaryOnDark,
      onPrimary: AppColors.onPrimaryOnDark,
      secondary: AppColors.accent,
      onSecondary: const Color(0xFF241A00),
      secondaryContainer: AppColors.accent.withValues(alpha: 0.22),
      onSecondaryContainer: Colors.white,
      error: const Color(0xFFF3746E),
      onError: const Color(0xFF2B0A08),
      surface: AppColors.surfaceDark,
      onSurface: AppColors.textPrimaryDark,
      onSurfaceVariant: AppColors.textSecondaryDark,
      outline: AppColors.borderDark,
      outlineVariant: const Color(0xFF262C38),
    );

    ThemeData buildTheme(
      ColorScheme scheme, {
      required Color scaffoldBg,
      required Color cardBg,
    }) {
      return ThemeData(
        useMaterial3: true,
        fontFamily: 'Cairo',
        colorScheme: scheme,
        scaffoldBackgroundColor: scaffoldBg,
        appBarTheme: AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 2,
          backgroundColor: cardBg,
          foregroundColor: scheme.onSurface,
          titleTextStyle: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: scheme.onSurface,
          ),
        ),
        // بطاقات بحواف مستديرة وظل ناعم خفيف لعمق بصري (بدل الشكل المسطح)
        cardTheme: CardThemeData(
          color: cardBg,
          elevation: 1.5,
          shadowColor: scheme.shadow.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          margin: EdgeInsets.zero,
        ),
        // حقول إدخال بحدود محددة (Outlined) مع تأثير تركيز سلس عند الضغط
        // (الانتقال بين enabledBorder و focusedBorder يُحرَّك تلقائيًا وبسلاسة
        // عبر InputDecorator نفسه، بدون أي كود إضافي)
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.outline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.primary, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.error, width: 1.6),
          ),
          labelStyle: TextStyle(color: scheme.onSurfaceVariant),
          floatingLabelStyle: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 3,
          extendedTextStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          side: BorderSide.none,
        ),
        drawerTheme: DrawerThemeData(
          backgroundColor: cardBg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.horizontal(left: Radius.circular(0)),
          ),
        ),
      );
    }

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'كشف حصر الكميات الكهربائية',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          navigatorObservers: [appRouteObserver],
          // ملاحظة: لتفعيل الترجمة الكاملة (تقويم عربي في DatePicker ...)
          // أضف flutter_localizations في pubspec وفعّل السطرين التاليين:
          // localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // supportedLocales: const [Locale('ar')],
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          theme: buildTheme(lightScheme, scaffoldBg: AppColors.background, cardBg: AppColors.surface),
          darkTheme: buildTheme(darkScheme,
              scaffoldBg: AppColors.backgroundDark, cardBg: AppColors.surfaceDark),
          themeMode: mode,
          home: showOnboarding
              ? OnboardingScreen(
                  onFinish: () => DatabaseHelper.instance
                      .setSetting(kOnboardingSeenSetting, 'true'),
                )
              : const HomeScreen(),
        );
      },
    );
  }
}
