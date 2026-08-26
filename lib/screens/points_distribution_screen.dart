import 'package:flutter/material.dart';

import '../models/property.dart';
import '../services/points_coefficients_service.dart';
import '../services/table_schema_service.dart';
import '../widgets/points_distribution_panel.dart';

/// شاشة "توزيع النقاط": إن فُتحت بدون [property] فهي تضبط المعاملات العامة
/// المشتركة بين كل العمارات (من الشريط الجانبي الرئيسي، بجانب "هيكل الجداول").
/// وإن فُتحت مع [property] فهي تخصّص معاملات مختلفة لهذه العمارة فقط، فوق
/// الإعداد العام (من خيارات شاشة الجدول).
class PointsDistributionScreen extends StatefulWidget {
  final Property? property;

  const PointsDistributionScreen({super.key, this.property});

  @override
  State<PointsDistributionScreen> createState() => _PointsDistributionScreenState();
}

enum _LoadStatus { loading, ready, error }

class _PointsDistributionScreenState extends State<PointsDistributionScreen> {
  _LoadStatus _status = _LoadStatus.loading;
  TableSchemaController? _schemaCtrl;
  PointsCoefficientsController? _pointsCtrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = _LoadStatus.loading);
    try {
      final schema = await TableSchemaController.load();
      final points = widget.property?.id != null
          ? await PointsCoefficientsController.loadForProperty(widget.property!.id!)
          : await PointsCoefficientsController.loadGlobal();
      if (!mounted) return;
      setState(() {
        _schemaCtrl = schema;
        _pointsCtrl = points;
        _status = _LoadStatus.ready;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = _LoadStatus.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPropertyScope = widget.property != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isPropertyScope ? 'نقاط: ${widget.property!.name}' : 'توزيع النقاط'),
      ),
      body: switch (_status) {
        _LoadStatus.loading => const Center(child: CircularProgressIndicator()),
        _LoadStatus.error => _ErrorState(onRetry: _load),
        _LoadStatus.ready => Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                color: scheme.primaryContainer.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isPropertyScope
                            ? 'هذه المعاملات خاصة بهذه العمارة فقط ولا تؤثر على غيرها'
                            : 'حدد معامل النقاط لكل صنف - يطبَّق تلقائيًا على كل العمارات ما لم تُخصَّص عمارة بعينها',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PointsDistributionPanel(
                  schemaController: _schemaCtrl!,
                  pointsController: _pointsCtrl!,
                ),
              ),
            ],
          ),
      },
    );
  }
}

/// حالة فشل تحميل هيكل الجدول أو معاملات النقاط (مثلًا خطأ في قاعدة
/// البيانات المحلية) - تعرض زر إعادة محاولة بدل ترك المستخدم أمام دوّارة
/// تحميل لا تنتهي أبدًا.
class _ErrorState extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: scheme.error),
            const SizedBox(height: 12),
            Text('تعذّر تحميل بيانات توزيع النقاط',
                style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('تحقق من الاتصال بقاعدة البيانات المحلية ثم حاول مجددًا',
                style: TextStyle(color: scheme.outline, fontSize: 12), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}
