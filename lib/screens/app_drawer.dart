import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../main.dart';
import '../utils/app_colors.dart';
import '../utils/app_constants.dart';
import '../utils/app_transitions.dart';
import 'property_trash_screen.dart';
import 'points_distribution_screen.dart';
import 'table_structure_screen.dart';

/// الشريط الجانبي الرئيسي للتطبيق - يجمع إعدادات المظهر، سلة مهملات
/// العمارات، والنسخ الاحتياطي/الاستعادة في مكان واحد يسهل الوصول له من أي شاشة
class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  int _trashCount = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadTrashCount();
  }

  Future<void> _loadTrashCount() async {
    final trashed = await DatabaseHelper.instance.getTrashedProperties();
    if (mounted) setState(() => _trashCount = trashed.length);
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareBackup() async {
    await _runBusy(() async {
      final path = await DatabaseHelper.instance.getDbFilePath();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          text: 'نسخة احتياطية - تطبيق كشف حصر الكميات الكهربائية',
        ),
      );
    });
  }

  Future<void> _restoreBackup() async {
    final confirmStart = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('استعادة من نسخة احتياطية'),
        content: const Text(
            'سيتم اختيار ملف نسخة احتياطية (.db) واستبدال كل البيانات الحالية '
            'في التطبيق به بالكامل. هذا الإجراء لا يمكن التراجع عنه. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('اختيار الملف والمتابعة'),
          ),
        ],
      ),
    );
    if (confirmStart != true) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      dialogTitle: 'اختر ملف النسخة الاحتياطية',
    );
    final path = result?.files.single.path;
    if (path == null) return;

    await _runBusy(() async {
      await DatabaseHelper.instance.closeAndReplaceDb(File(path));
    });

    if (mounted) {
      Navigator.pop(context); // إغلاق الشريط الجانبي
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت استعادة النسخة الاحتياطية بنجاح')));
    }
  }

  Future<void> _chooseRetentionDays() async {
    final current = await DatabaseHelper.instance.getSetting(
        kPropertyTrashDaysSetting,
        defaultValue: kDefaultPropertyTrashDays);
    if (!mounted) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('مدة الاحتفاظ بسلة مهملات العمارات'),
        children: [
          for (final days in ['7', '15', '30', '60'])
            RadioListTile<String>(
              value: days,
              groupValue: current,
              title: Text('$days يومًا'),
              onChanged: (v) => Navigator.pop(context, v),
            ),
        ],
      ),
    );
    if (selected != null) {
      await DatabaseHelper.instance.setSetting(kPropertyTrashDaysSetting, selected);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم ضبط مدة الاحتفاظ على $selected يومًا')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Drawer(
      child: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  decoration: BoxDecoration(color: scheme.primary),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: scheme.onPrimary.withValues(alpha: 0.15),
                        child: Icon(Icons.electrical_services, color: scheme.onPrimary, size: 28),
                      ),
                      const SizedBox(height: 10),
                      Text(AppConstants.appName,
                          style: TextStyle(
                              color: scheme.onPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(AppConstants.contractorName,
                          style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.85), fontSize: 12.5)),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('المظهر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: themeModeNotifier,
                  builder: (context, mode, _) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            label: Text('فاتح')),
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),
                            label: Text('تلقائي')),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            label: Text('داكن')),
                      ],
                      selected: {mode},
                      onSelectionChanged: (s) => setAppThemeMode(s.first),
                      showSelectedIcon: false,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Divider(),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('إدارة الجدول والبيانات',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    // Material شفافة ضرورية هنا: ListTile يرسم خلفيته وتأثير
                    // الضغط (ink splash) على أقرب Material أب له، والـ
                    // DecoratedBox أعلاه ليس Material فيحجب ذلك التأثير
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.dashboard_customize_outlined,
                                size: 18, color: scheme.onPrimaryContainer),
                          ),
                          title: const Text('هيكل الجدول'),
                          subtitle: const Text('إدارة الأقسام والأعمدة الديناميكية'),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () async {
                            Navigator.pop(context);
                            await Navigator.push(
                              context,
                              smoothRoute(const TableStructureScreen()),
                            );
                          },
                        ),
                        Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: scheme.outlineVariant.withValues(alpha: 0.5)),
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.calculate_outlined,
                                size: 18, color: AppColors.accent),
                          ),
                          title: const Text('توزيع النقاط'),
                          subtitle: const Text('معامل نقاط كل صنف (عام لكل العمارات)'),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () async {
                            Navigator.pop(context);
                            await Navigator.push(
                              context,
                              smoothRoute(const PointsDistributionScreen()),
                            );
                          },
                        ),
                        Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: scheme.outlineVariant.withValues(alpha: 0.5)),
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.delete_sweep_outlined,
                                size: 18, color: scheme.onErrorContainer),
                          ),
                          title: const Text('سلة مهملات العمارات'),
                          subtitle: Text('$_trashCount عمارة محذوفة'),
                          trailing: const Icon(Icons.chevron_left),
                          onTap: () async {
                            Navigator.pop(context);
                            await Navigator.push(
                              context,
                              smoothRoute(const PropertyTrashScreen()),
                            );
                            _loadTrashCount();
                          },
                        ),
                      ],
                    ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('مدة الاحتفاظ بالسلة'),
                  subtitle: const Text('كم يومًا قبل الحذف النهائي التلقائي'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _chooseRetentionDays,
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Divider(),
                ),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('نسخة احتياطية'),
                  subtitle: const Text('مشاركة ملف كل بياناتك لحفظه أو نقله'),
                  onTap: _shareBackup,
                ),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('استعادة من نسخة احتياطية'),
                  subtitle: const Text('يستبدل كل بياناتك الحالية بالملف المختار'),
                  onTap: _restoreBackup,
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Divider(),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('حول التطبيق'),
                  onTap: () {
                    Navigator.pop(context);
                    showAboutDialog(
                      context: context,
                      applicationName: AppConstants.appName,
                      applicationVersion: '1.0.0',
                    );
                  },
                ),
              ],
            ),
          ),
          if (_busy)
            Container(
              color: Colors.black.withValues(alpha: 0.15),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
