import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/property.dart';
import '../models/room_inventory.dart';
import '../utils/app_colors.dart';

class TrashScreen extends StatefulWidget {
  final Property property;
  const TrashScreen({super.key, required this.property});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  List<RoomInventory> _trashed = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getTrashedRooms(widget.property.id!);
    setState(() {
      _trashed = list;
      _loading = false;
    });
  }

  Future<void> _restore(RoomInventory r) async {
    await DatabaseHelper.instance.restoreRoom(r.id!);
    _load();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تمت استعادة "${r.roomName}"')));
    }
  }

  Future<void> _deleteForever(RoomInventory r) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف نهائي'),
        content: Text('سيتم حذف "${r.roomName}" نهائيًا ولا يمكن التراجع عن هذا الإجراء.'),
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
      await DatabaseHelper.instance.permanentlyDeleteRoom(r.id!);
      _load();
    }
  }

  Future<void> _emptyTrash() async {
    if (_trashed.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إفراغ سلة المهملات'),
        content: const Text('سيتم حذف كل العناصر الموجودة بالسلة نهائيًا. متابعة؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('إفراغ السلة'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await DatabaseHelper.instance.emptyTrash(widget.property.id!);
      _load();
    }
  }

  String _fmt(DateTime d) =>
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سلة المهملات'),
        actions: [
          IconButton(
            tooltip: 'إفراغ السلة',
            icon: const Icon(Icons.delete_forever_outlined),
            onPressed: _trashed.isEmpty ? null : _emptyTrash,
          ),
        ],
      ),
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
                      const Text('سلة المهملات فارغة'),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    itemCount: _trashed.length,
                    itemBuilder: (context, i) {
                      final r = _trashed[i];
                      return Dismissible(
                        key: ValueKey(r.id),
                        background: Container(
                          color: AppColors.success,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Icon(Icons.restore, color: Colors.white),
                        ),
                        secondaryBackground: Container(
                          color: AppColors.danger,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Icon(Icons.delete_forever, color: Colors.white),
                        ),
                        confirmDismiss: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            await _restore(r);
                          } else {
                            await _deleteForever(r);
                          }
                          return false; // القائمة تُحدَّث عبر _load أصلًا
                        },
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.meeting_room_outlined)),
                          title: Text(r.roomName),
                          subtitle: Text(
                              r.deletedAt != null ? 'حُذفت في ${_fmt(r.deletedAt!)}' : ''),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'استعادة',
                                icon: const Icon(Icons.restore),
                                onPressed: () => _restore(r),
                              ),
                              IconButton(
                                tooltip: 'حذف نهائي',
                                icon: const Icon(Icons.delete_forever, color: AppColors.danger),
                                onPressed: () => _deleteForever(r),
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
