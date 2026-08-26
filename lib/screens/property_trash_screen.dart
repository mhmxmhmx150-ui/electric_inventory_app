import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/property.dart';
import '../utils/app_colors.dart';

/// سلة مهملات العمارات - تعرض العمارات المحذوفة مع عدد الأيام المتبقية قبل
/// الحذف النهائي التلقائي، وتتيح الاستعادة أو الحذف الفوري
class PropertyTrashScreen extends StatefulWidget {
  const PropertyTrashScreen({super.key});

  @override
  State<PropertyTrashScreen> createState() => _PropertyTrashScreenState();
}

class _PropertyTrashScreenState extends State<PropertyTrashScreen> {
  List<Property> _trashed = [];
  bool _loading = true;
  int _retentionDays = 30;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // ينظف أي عمارة تجاوزت مدة الاحتفاظ قبل عرض القائمة
    await DatabaseHelper.instance.purgeExpiredProperties();
    final daysStr = await DatabaseHelper.instance
        .getSetting(kPropertyTrashDaysSetting, defaultValue: kDefaultPropertyTrashDays);
    final list = await DatabaseHelper.instance.getTrashedProperties();
    setState(() {
      _trashed = list;
      _retentionDays = int.tryParse(daysStr ?? '') ?? 30;
      _loading = false;
    });
  }

  Future<void> _restore(Property p) async {
    await DatabaseHelper.instance.restoreProperty(p.id!);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تمت استعادة "${p.name}"')));
    }
  }

  Future<void> _deleteForever(Property p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف نهائي'),
        content: Text(
            'سيتم حذف "${p.name}" وكل بيانات الجرد الخاصة بها نهائيًا ولا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await DatabaseHelper.instance.deleteProperty(p.id!);
      _load();
    }
  }

  int _daysLeft(Property p) {
    if (p.deletedAt == null) return _retentionDays;
    final expiry = p.deletedAt!.add(Duration(days: _retentionDays));
    final left = expiry.difference(DateTime.now()).inDays;
    return left < 0 ? 0 : left;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سلة مهملات العمارات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _trashed.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_outline,
                          size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                      const SizedBox(height: 8),
                      const Text('سلة مهملات العمارات فارغة'),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _trashed.length,
                    itemBuilder: (context, i) {
                      final p = _trashed[i];
                      final daysLeft = _daysLeft(p);
                      final urgent = daysLeft <= 3;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: urgent
                                ? AppColors.danger.withValues(alpha: 0.12)
                                : Theme.of(context).colorScheme.primaryContainer,
                            child: Icon(Icons.apartment,
                                color: urgent ? AppColors.danger : null),
                          ),
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (p.deletedAt != null)
                                Text('حُذفت في ${DateFormat('yyyy/MM/dd').format(p.deletedAt!)}'),
                              Text(
                                daysLeft == 0
                                    ? 'ستُحذف نهائيًا قريبًا جدًا'
                                    : 'سيُحذف نهائيًا خلال $daysLeft يوم',
                                style: TextStyle(
                                  color: urgent ? AppColors.danger : AppColors.inProgress,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'استعادة',
                                icon: const Icon(Icons.restore),
                                onPressed: () => _restore(p),
                              ),
                              IconButton(
                                tooltip: 'حذف نهائي',
                                icon: const Icon(Icons.delete_forever, color: AppColors.danger),
                                onPressed: () => _deleteForever(p),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
