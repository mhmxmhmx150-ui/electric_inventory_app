import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/property.dart';

class AddEditPropertyScreen extends StatefulWidget {
  final Property? property;
  const AddEditPropertyScreen({super.key, this.property});

  @override
  State<AddEditPropertyScreen> createState() => _AddEditPropertyScreenState();
}

class _AddEditPropertyScreenState extends State<AddEditPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _locationCtrl;
  late TextEditingController _inspectorCtrl;
  late DateTime _date;
  late String _status;

  bool get _isEdit => widget.property != null;

  @override
  void initState() {
    super.initState();
    final p = widget.property;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _locationCtrl = TextEditingController(text: p?.location ?? '');
    _inspectorCtrl = TextEditingController(text: p?.inspector ?? '');
    _date = p?.date ?? DateTime.now();
    _status = p?.status ?? 'جارٍ';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _inspectorCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final property = Property(
      id: widget.property?.id,
      name: _nameCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      inspector: _inspectorCtrl.text.trim(),
      date: _date,
      status: _status,
      // عند التعديل نحافظ على أي توقيع/تخصيص نقاط محفوظ سابقًا بدل فقدانه
      signaturePath: widget.property?.signaturePath,
      pointsOverrides: widget.property?.pointsOverrides,
    );

    if (_isEdit) {
      await DatabaseHelper.instance.updateProperty(property);
    } else {
      await DatabaseHelper.instance.insertProperty(property);
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'تعديل بيانات العمارة' : 'عمارة جديدة')),
      body: Form(
        key: _formKey,
        // حقول بحدود محددة (Outlined) وتأثير تركيز سلس - كلها موروثة تلقائيًا
        // من InputDecorationTheme الموحّد في main.dart، دون أي تكرار هنا
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'الاسم / العمارة'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'الموقع (اختياري)'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _inspectorCtrl,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'الفني القائم بالجرد (اختياري)'),
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'من تاريخ',
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                child: Text(DateFormat('yyyy/MM/dd').format(_date)),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'حالة الجرد'),
              items: const [
                DropdownMenuItem(value: 'جارٍ', child: Text('جارٍ')),
                DropdownMenuItem(value: 'مكتمل', child: Text('مكتمل')),
              ],
              onChanged: (v) => setState(() => _status = v ?? 'جارٍ'),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.save_outlined),
              label: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}
