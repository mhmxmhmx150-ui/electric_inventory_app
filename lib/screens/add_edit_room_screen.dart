import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../db/database_helper.dart';
import '../models/room_inventory.dart';

class AddEditRoomScreen extends StatefulWidget {
  final int propertyId;
  final int nextRowOrder;
  final RoomInventory? existing;

  const AddEditRoomScreen({
    super.key,
    required this.propertyId,
    required this.nextRowOrder,
    this.existing,
  });

  @override
  State<AddEditRoomScreen> createState() => _AddEditRoomScreenState();
}

class _AddEditRoomScreenState extends State<AddEditRoomScreen> {
  final _formKey = GlobalKey<FormState>();
  late RoomInventory _room;
  late TextEditingController _roomNameCtrl;
  late TextEditingController _notesCtrl;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _room = widget.existing ??
        RoomInventory(propertyId: widget.propertyId, rowOrder: widget.nextRowOrder);
    _roomNameCtrl = TextEditingController(text: _room.roomName);
    _notesCtrl = TextEditingController(text: _room.notes);
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 70);
    if (photo != null) setState(() => _room.photoPath = photo.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _room.roomName = _roomNameCtrl.text.trim();
    _room.notes = _notesCtrl.text.trim();

    if (_isEdit) {
      await DatabaseHelper.instance.updateRoom(_room);
    } else {
      await DatabaseHelper.instance.insertRoom(_room);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'تعديل غرفة' : 'إضافة غرفة جديدة')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _roomNameCtrl,
              decoration: const InputDecoration(labelText: 'اسم الغرفة'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null,
            ),
            const SizedBox(height: 16),

            _Section(title: 'نوع المفاتيح', children: [
              _counter('مفاتيح فردية (1)', _room.switch1, (v) => _room.switch1 = v),
              _counter('مفاتيح مزدوجة (2)', _room.switch2, (v) => _room.switch2 = v),
              _counter('مفاتيح ثلاثية (3)', _room.switch3, (v) => _room.switch3 = v),
              _counter('مفاتيح رباعية (4)', _room.switch4, (v) => _room.switch4 = v),
            ]),

            _Section(title: 'تجهيزات عامة', children: [
              _counter('سخان', _room.heater, (v) => _room.heater = v),
              _counter('دش', _room.shower, (v) => _room.shower = v),
              _counter('تلفون', _room.phone, (v) => _room.phone = v),
              _counter('سماعة', _room.speaker, (v) => _room.speaker = v),
              _counter('فيوز عظم', _room.fuse, (v) => _room.fuse = v),
              _counter('عوامة', _room.floatSwitch, (v) => _room.floatSwitch = v),
            ]),

            _Section(title: 'مأخذ', children: [
              _counter('مأخذ - كهرباء', _room.socketElectricity,
                  (v) => _room.socketElectricity = v),
              _counter('مأخذ - طاقة', _room.socketPower, (v) => _room.socketPower = v),
            ]),

            _Section(title: 'قابس', children: [
              _counter('قابس - كهرباء', _room.plugElectricity,
                  (v) => _room.plugElectricity = v),
              _counter('قابس - طاقة', _room.plugPower, (v) => _room.plugPower = v),
            ]),

            _Section(title: 'الإنارة', children: [
              _counter('سهاري', _room.sahari, (v) => _room.sahari = v),
              _counter('نجف', _room.najaf, (v) => _room.najaf = v),
              _counter('سبوت لايت', _room.spotLight, (v) => _room.spotLight = v),
              _counter('مخفي', _room.hidden, (v) => _room.hidden = v),
              _counter('مراوح', _room.fans, (v) => _room.fans = v),
            ]),

            _Section(title: 'القواطع (بالأمبير)', children: [
              _counter('15A', _room.breaker15, (v) => _room.breaker15 = v),
              _counter('20A', _room.breaker20, (v) => _room.breaker20 = v),
              _counter('30A', _room.breaker30, (v) => _room.breaker30 = v),
              _counter('50A', _room.breaker50, (v) => _room.breaker50 = v),
              _counter('فرعي', _room.breakerSub, (v) => _room.breakerSub = v),
              _counter('رئيسي', _room.breakerMain, (v) => _room.breakerMain = v),
              _counter('3 فاز', _room.phase3, (v) => _room.phase3 = v),
            ]),

            _Section(title: 'التغذية', children: [
              _counter('تغذيات (متر)', _room.feeds, (v) => _room.feeds = v),
            ]),

            _Section(title: 'ملاحظات إضافية', children: [
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات'),
              ),
            ]),

            const SizedBox(height: 8),
            _Section(title: 'صورة توثيقية (اختياري)', children: [
              if (_room.photoPath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(_room.photoPath!), height: 160, fit: BoxFit.cover),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(_room.photoPath == null ? 'التقاط صورة' : 'استبدال الصورة'),
              ),
            ]),

            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('حفظ الغرفة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counter(String label, int value, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => setState(() {
              if (value > 0) onChanged(value - 1);
            }),
          ),
          SizedBox(
              width: 28,
              child: Text(value.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => setState(() => onChanged(value + 1)),
          ),
        ],
      ),
    );
  }

}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const Divider(),
            ...children,
          ],
        ),
      ),
    );
  }
}
