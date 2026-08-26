import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../main.dart';
import '../models/property.dart';
import '../services/share_print_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_transitions.dart';
import 'add_edit_property_screen.dart';
import 'app_drawer.dart';
import 'inventory_grid_screen.dart';

/// عمارة لديها تخصيص نقاط خاص بها (مختلف عن الإعداد العام في "توزيع النقاط")
bool _hasCustomPoints(Property p) {
  final raw = p.pointsOverrides;
  return raw != null && raw.trim().isNotEmpty && raw.trim() != '{}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  List<Property> _all = [];
  List<Property> _filtered = [];
  bool _loading = true;
  bool _busy = false;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didPopNext() {
    // يُستدعى تلقائيًا عند العودة لهذه الشاشة من شاشة أخرى (مثل بعد استعادة نسخة احتياطية)
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await DatabaseHelper.instance.purgeExpiredProperties();
    final list = await DatabaseHelper.instance.getProperties();
    setState(() {
      _all = list;
      _filtered = _applyFilter(list, _searchCtrl.text);
      _loading = false;
    });
  }

  List<Property> _applyFilter(List<Property> list, String query) {
    if (query.trim().isEmpty) return list;
    return list.where((p) => p.name.toLowerCase().contains(query.toLowerCase())).toList();
  }

  void _filter(String query) {
    setState(() => _filtered = _applyFilter(_all, query));
  }

  Future<void> _openAdd() async {
    final result = await Navigator.push<bool>(
      context,
      smoothRoute(const AddEditPropertyScreen()),
    );
    if (result == true) _load();
  }

  Future<void> _openDetail(Property p) async {
    await Navigator.push(
      context,
      smoothRoute(InventoryGridScreen(property: p)),
    );
    _load();
  }

  Future<void> _delete(Property p) async {
    final daysStr = await DatabaseHelper.instance
        .getSetting(kPropertyTrashDaysSetting, defaultValue: kDefaultPropertyTrashDays);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('نقل إلى سلة المهملات'),
        content: Text(
            'سيتم نقل "${p.name}" إلى سلة المهملات، وستُحذف نهائيًا تلقائيًا خلال '
            '$daysStr يومًا ما لم تستعدها قبل ذلك. متابعة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: const Text('نقل للسلة')),
        ],
      ),
    );
    if (confirm == true && p.id != null) {
      await DatabaseHelper.instance.softDeleteProperty(p.id!);
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('نُقلت "${p.name}" إلى سلة المهملات'),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              await DatabaseHelper.instance.restoreProperty(p.id!);
              _load();
            },
          ),
        ));
      }
    }
  }

  Future<void> _quickShare(Property p, String format) async {
    setState(() => _busy = true);
    try {
      final rooms = await DatabaseHelper.instance.getRooms(p.id!);
      if (rooms.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('لا توجد بيانات جرد بهذه العمارة بعد')));
        }
        return;
      }
      if (format == 'pdf') {
        await SharePrintService.sharePdf(property: p, rooms: rooms);
      } else {
        await SharePrintService.shareExcel(property: p, rooms: rooms);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('كشف حصر الكميات الكهربائية'),
      ),
      drawer: const AppDrawer(),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _filter,
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم العمارة...',
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _filtered.isEmpty
                        ? _EmptyState(onAdd: _openAdd, hasAny: _all.isNotEmpty)
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                              itemCount: _filtered.length,
                              itemBuilder: (context, i) {
                                final p = _filtered[i];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => _openDetail(p),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 24,
                                            backgroundColor: scheme.primaryContainer,
                                            child: Icon(Icons.apartment,
                                                color: scheme.onPrimaryContainer),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(p.name,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 15)),
                                                    ),
                                                    if (_hasCustomPoints(p)) ...[
                                                      const SizedBox(width: 6),
                                                      Tooltip(
                                                        message:
                                                            'نقاط مخصّصة لهذه العمارة (لا تتبع توزيع النقاط العام)',
                                                        child: Container(
                                                          padding: const EdgeInsets.all(3),
                                                          decoration: BoxDecoration(
                                                            color: AppColors.pointsAccent
                                                                .withValues(alpha: 0.14),
                                                            shape: BoxShape.circle,
                                                          ),
                                                          child: const Icon(Icons.auto_awesome,
                                                              size: 11, color: AppColors.pointsAccent),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${p.location.isEmpty ? "" : "${p.location} • "}'
                                                  '${DateFormat('yyyy/MM/dd').format(p.date)}',
                                                  style: TextStyle(
                                                      fontSize: 12.5, color: scheme.onSurfaceVariant),
                                                ),
                                                const SizedBox(height: 6),
                                                _StatusChip(status: p.status),
                                              ],
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            icon: const Icon(Icons.more_vert),
                                            onSelected: (value) {
                                              if (value == 'share_pdf') {
                                                _quickShare(p, 'pdf');
                                              } else if (value == 'share_excel') {
                                                _quickShare(p, 'excel');
                                              } else if (value == 'delete') {
                                                _delete(p);
                                              }
                                            },
                                            itemBuilder: (_) => const [
                                              PopupMenuItem(
                                                value: 'share_pdf',
                                                child: ListTile(
                                                  leading: Icon(Icons.picture_as_pdf_outlined),
                                                  title: Text('مشاركة PDF'),
                                                  contentPadding: EdgeInsets.zero,
                                                  dense: true,
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'share_excel',
                                                child: ListTile(
                                                  leading: Icon(Icons.grid_on_outlined),
                                                  title: Text('مشاركة Excel'),
                                                  contentPadding: EdgeInsets.zero,
                                                  dense: true,
                                                ),
                                              ),
                                              PopupMenuDivider(),
                                              PopupMenuItem(
                                                value: 'delete',
                                                child: ListTile(
                                                  leading: Icon(Icons.delete_outline,
                                                      color: AppColors.danger),
                                                  title: Text('حذف',
                                                      style: TextStyle(color: AppColors.danger)),
                                                  contentPadding: EdgeInsets.zero,
                                                  dense: true,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
          if (_busy)
            Container(
              color: Colors.black.withValues(alpha: 0.15),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text('عمارة جديدة'),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(left: 5),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Text(
            status,
            style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  final bool hasAny;
  const _EmptyState({required this.onAdd, required this.hasAny});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.electrical_services,
              size: 72, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35)),
          const SizedBox(height: 12),
          Text(hasAny ? 'لا توجد نتائج مطابقة للبحث' : 'لا توجد عمارات مضافة بعد'),
          if (!hasAny) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('إضافة عمارة جديدة'),
            ),
          ],
        ],
      ),
    );
  }
}
