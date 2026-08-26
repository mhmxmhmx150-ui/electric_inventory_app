import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/property.dart';
import '../models/room_inventory.dart';
import '../services/share_print_service.dart';
import '../utils/app_colors.dart';
import '../utils/inventory_columns.dart';
import 'add_edit_room_screen.dart';

class PropertyDetailScreen extends StatefulWidget {
  final Property property;
  const PropertyDetailScreen({super.key, required this.property});

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  List<RoomInventory> _rooms = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rooms = await DatabaseHelper.instance.getRooms(widget.property.id!);
    setState(() {
      _rooms = rooms;
      _loading = false;
    });
  }

  Future<void> _addRoom() async {
    final nextOrder =
        await DatabaseHelper.instance.nextRowOrder(widget.property.id!);
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditRoomScreen(
          propertyId: widget.property.id!,
          nextRowOrder: nextOrder,
        ),
      ),
    );
    if (result == true) _load();
  }

  Future<void> _editRoom(RoomInventory room) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditRoomScreen(
          propertyId: widget.property.id!,
          nextRowOrder: room.rowOrder,
          existing: room,
        ),
      ),
    );
    if (result == true) _load();
  }

  Future<void> _deleteRoom(RoomInventory room) async {
    if (room.id == null) return;
    await DatabaseHelper.instance.deleteRoom(room.id!);
    _load();
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('حدث خطأ: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.property.name),
        actions: [
          IconButton(
            tooltip: 'طباعة',
            icon: const Icon(Icons.print_outlined),
            onPressed: _rooms.isEmpty || _busy
                ? null
                : () => _runBusy(() => SharePrintService.printInventory(
                    property: widget.property, rooms: _rooms)),
          ),
          PopupMenuButton<String>(
            tooltip: 'مشاركة',
            icon: const Icon(Icons.share_outlined),
            onSelected: (value) {
              if (value == 'pdf') {
                _runBusy(() => SharePrintService.sharePdf(
                    property: widget.property, rooms: _rooms));
              } else if (value == 'excel') {
                _runBusy(() => SharePrintService.shareExcel(
                    property: widget.property, rooms: _rooms));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('مشاركة PDF')),
              PopupMenuItem(value: 'excel', child: Text('مشاركة Excel (مطابق للأصل)')),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _rooms.isEmpty
                  ? const Center(child: Text('لا توجد غرف مضافة بعد لهذه العمارة'))
                  : _buildTable(),
          if (_busy)
            Container(
              color: Colors.black.withValues(alpha: 0.15),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRoom,
        icon: const Icon(Icons.add),
        label: const Text('إضافة غرفة'),
      ),
    );
  }

  Widget _buildTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: DataTable(
          headingRowColor:
              WidgetStateProperty.all(Theme.of(context).colorScheme.primaryContainer),
          columns: [
            ...InventoryColumns.subHeaders
                .map((h) => DataColumn(label: Text(h))),
            const DataColumn(label: Text('')), // أزرار تعديل/حذف
          ],
          rows: [
            for (var i = 0; i < _rooms.length; i++)
              DataRow(cells: [
                ..._rooms[i]
                    .toPrintRow(i + 1)
                    .map((v) => DataCell(Text(v.isEmpty ? '-' : v))),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, size: 18),
                      onPressed: () => _editRoom(_rooms[i]),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, size: 18, color: AppColors.danger),
                      onPressed: () => _deleteRoom(_rooms[i]),
                    ),
                  ],
                )),
              ]),
          ],
        ),
      ),
    );
  }
}
