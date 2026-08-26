import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_transitions.dart';
import 'home_screen.dart';

/// بيانات صفحة واحدة من صفحات الشاشات الترحيبية (Onboarding).
class _OnboardingPageData {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _OnboardingPageData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });
}

/// الشاشات الترحيبية (Onboarding) التي تُعرض لأول مرة فقط عند فتح التطبيق،
/// تعرّف المستخدم بأهم إمكانيات التطبيق بأسلوب عصري وسلس قبل الدخول
/// للشاشة الرئيسية. مبنيّة بالكامل بعناصر Flutter (بدون أي صور خارجية)
/// حتى تبقى خفيفة ومتجاوبة مع أي حجم شاشة.
///
/// [onFinish] مسؤول فقط عن حفظ إعداد "تمت مشاهدة الشاصات الترحيبية" في
/// قاعدة البيانات (يُستدعى من main.dart)؛ أما التنقّل للشاشة الرئيسية
/// فتتكفّل به الشاشة نفسها بعد اكتمال الحفظ.
class OnboardingScreen extends StatefulWidget {
  final Future<void> Function() onFinish;
  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final _pageController = PageController();
  late final AnimationController _floatController;

  int _index = 0;
  bool _finishing = false;

  static final List<_OnboardingPageData> _pages = [
    const _OnboardingPageData(
      icon: Icons.bolt_rounded,
      color: AppColors.primary,
      title: 'مرحبًا بك',
      subtitle:
          'رفيقك الرقمي لحصر وجرد الكميات الكهربائية بدقة واحترافية، دون أوراق ولا تعقيد.',
    ),
    const _OnboardingPageData(
      icon: Icons.apartment_rounded,
      color: AppColors.accent,
      title: 'نظّم عمارتك وشققك',
      subtitle:
          'أضف عمارة جديدة، قسّمها لغرف وشقق، وتابع حالة كل واحدة "جارٍ" أو "مكتمل" بلمسة واحدة.',
    ),
    const _OnboardingPageData(
      icon: Icons.grid_view_rounded,
      color: AppColors.pointsAccent,
      title: 'حصر دقيق بجدول ذكي',
      subtitle:
          'سجّل كل مادة وكمية كهربائية لكل غرفة عبر جدول مرن، مع نظام نقاط تلقائي يحسب لك الإجمالي فورًا.',
    ),
    const _OnboardingPageData(
      icon: Icons.ios_share_rounded,
      color: AppColors.success,
      title: 'شارك تقاريرك باحترافية',
      subtitle:
          'صدّر أي كشف كملف PDF أو Excel جاهز للطباعة، وشاركه فورًا عبر واتساب أو البريد أو أي تطبيق آخر.',
    ),
  ];

  bool get _isLast => _index == _pages.length - 1;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await widget.onFinish();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(smoothRoute(const HomeScreen()));
  }

  void _goNext() {
    if (_isLast) {
      _finish();
    } else {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final page = _pages[_index];

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        children: [
          // خلفية متدرّجة ناعمة تتلوّن حسب لون الصفحة الحالية، بانتقال سلس
          Positioned.fill(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    page.color.withValues(alpha: 0.10),
                    scheme.surface,
                    scheme.surface,
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // زر التخطي أعلى الشاشة (يختفي بسلاسة في آخر صفحة)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 8, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: _isLast ? 0 : 1,
                        child: IgnorePointer(
                          ignoring: _isLast,
                          child: TextButton(
                            onPressed: _finish,
                            child: Text(
                              'تخطي',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // الصفحات مع تأثير Parallax خفيف أثناء السحب بين الصفحات
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) {
                      return AnimatedBuilder(
                        animation: _pageController,
                        builder: (context, child) {
                          double delta;
                          if (_pageController.hasClients &&
                              _pageController.position.haveDimensions) {
                            delta = (_pageController.page ?? _index.toDouble()) - i;
                          } else {
                            delta = (_index - i).toDouble();
                          }
                          delta = delta.clamp(-1.0, 1.0);
                          return Opacity(
                            opacity: (1 - delta.abs()).clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(delta * 32, 0),
                              child: child,
                            ),
                          );
                        },
                        child: _OnboardingPage(
                          data: _pages[i],
                          floatController: _floatController,
                        ),
                      );
                    },
                  ),
                ),

                // مؤشر الصفحات + زر الإجراء الرئيسي
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_pages.length, (i) {
                          final active = i == _index;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: active ? 26 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active ? page.color : scheme.outlineVariant,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          onPressed: _finishing ? null : _goNext,
                          style: FilledButton.styleFrom(
                            backgroundColor: page.color,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: page.color.withValues(alpha: 0.6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: _finishing
                                ? const SizedBox(
                                    key: ValueKey('loading'),
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    key: ValueKey(_isLast),
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _isLast ? 'ابدأ الآن' : 'التالي',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        _isLast
                                            ? Icons.check_circle_rounded
                                            : Icons.arrow_back_rounded,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// محتوى صفحة ترحيبية واحدة: رسم توضيحي دائري متحرك + عنوان + وصف.
class _OnboardingPage extends StatelessWidget {
  final _OnboardingPageData data;
  final AnimationController floatController;

  const _OnboardingPage({required this.data, required this.floatController});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _FloatingIllustration(
            color: data.color,
            icon: data.icon,
            controller: floatController,
          ),
          const SizedBox(height: 48),
          Text(
            data.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            data.subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// رسم توضيحي دائري "عائم" بتأثير نبض هادئ وهالة متوهجة خلف الأيقونة،
/// مبني بالكامل بعناصر Flutter (بدون صور خارجية) حتى يبقى خفيفًا وحادّ
/// الوضوح على أي حجم شاشة.
class _FloatingIllustration extends StatelessWidget {
  final Color color;
  final IconData icon;
  final AnimationController controller;

  const _FloatingIllustration({
    required this.color,
    required this.icon,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(controller.value);
        final dy = -6 + (t * 12); // حركة عمودية خفيفة (تنفّس هادئ)
        final scale = 1.0 + (t * 0.03); // نبض خفيف جدًا
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: SizedBox(
        width: 220,
        height: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // دوائر خلفية زخرفية شفافة (هالة متدرّجة الشفافية)
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.08),
              ),
            ),
            Container(
              width: 168,
              height: 168,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.12),
              ),
            ),
            // الحاوية الرئيسية للأيقونة، بتدرّج لوني وظل متوهج
            Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(38),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, Color.lerp(color, Colors.black, 0.18)!],
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.38),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Icon(icon, size: 58, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
