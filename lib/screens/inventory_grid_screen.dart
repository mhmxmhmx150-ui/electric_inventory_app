import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/property.dart';
import '../models/room_inventory.dart';
import '../models/table_schema.dart';
import '../services/points_coefficients_service.dart';
import '../services/points_service.dart';
import '../services/share_print_service.dart';
import '../services/table_schema_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_transitions.dart';
import '../widgets/table_structure_drawer.dart';
import 'pdf_preview_screen.dart';
import 'points_distribution_screen.dart';
import 'trash_screen.dart';

const String _kTrashSettingKey = 'trash_enabled';

/// شاشة الجدول التفاعلي (Grid) - نفس تجربة الكشف الورقي بالضبط، بإضافات
/// احترافية: تكبير/تصغير بإيماءة القرص (Pinch) وأزرار دقيقة، إضافة غرفة
/// من داخل الجدول نفسه (بنفس فكرة إكسل/جوجل شيتس)، وسلة مهملات قابلة للتفعيل.
/// كما تدعم الآن إعادة هيكلة الجدول ديناميكيًا (أقسام وأعمدة) من شريط جانبي.
class InventoryGridScreen extends StatefulWidget {
  final Property property;
  const InventoryGridScreen({super.key, required this.property});

  @override
  State<InventoryGridScreen> createState() => _InventoryGridScreenState();
}

class _InventoryGridScreenState extends State<InventoryGridScreen> {
  static const double _roomColWidth = 140;
  static const double _numColWidth = 46;
  static const double _textColWidth = 90;
  static const double _rowHeight = 46;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<RoomInventory> _rooms = [];
  bool _loading = true;
  bool _busy = false;
  bool _trashEnabled = true;
  int _trashCount = 0;

  TableSchemaController? _schemaCtrl;

  // نظام النقاط: تُحمَّل المعاملات فقط عند الطلب (زر "حسب النقاط" أو عند
  // المشاركة الصريحة لكشف النقاط) - لا علاقة مباشرة بينهما لضمان عدم تسرب
  // النقاط بالخطأ عند مشاركة كشف المواد العادي
  bool _showPoints = false;
  bool _loadingPoints = false;
  Map<String, double> _pointCoeffs = {};
  // هل لهذه العمارة نقاط مخصّصة (مختلفة عن الإعداد العام)؟ تُستخدم لعرض
  // Badge صغير يوضّح أن هذه العمارة لا تتبع القيم الافتراضية
  bool _hasCustomPoints = false;

  final TransformationController _transformCtrl = TransformationController();
  final Map<String, TextEditingController> _controllers = {};
  // إشعارات إجمالي كل عمود - مفتاحة بمعرّف العمود (TableColumn.id) حتى تبقى
  // صحيحة حتى لو أضيفت/حُذفت أعمدة أخرى من الشريط الجانبي أثناء الاستخدام
  final Map<String, ValueNotifier<int>> _colTotals = {};
  final TextEditingController _newRoomCtrl = TextEditingController();
  final FocusNode _newRoomFocus = FocusNode();
  int? _editingRoomId; // الغرفة الجاري إعادة تسميتها حاليًا (إن وجدت)

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final setting = await DatabaseHelper.instance
        .getSetting(_kTrashSettingKey, defaultValue: 'true');
    _trashEnabled = setting != 'false';
    _hasCustomPoints = _isCustomPointsJson(widget.property.pointsOverrides);

    final schemaCtrl = await TableSchemaController.load();
    // يُعاد مزامنة إشعارات الإجمالي مع الأعمدة الحالية في كل مرة يتغيّر فيها
    // الهيكل (إضافة/حذف عمود) - هذا وحده، وليس إعادة تحميل الغرف من القاعدة
    schemaCtrl.addListener(_syncTotalsWithSchema);
    _schemaCtrl = schemaCtrl;

    await _load();
  }

  bool _isCustomPointsJson(String? raw) =>
      raw != null && raw.trim().isNotEmpty && raw.trim() != '{}';

  /// يُستدعى فور العودة من "تخصيص نقاط هذه العمارة" - يعيد قراءة حالة
  /// التخصيص من القاعدة (لأن widget.property قد لا تعكس آخر تعديل)، ويحدّث
  /// الجدول لحظيًا إن كان عرض النقاط مفعّلًا، دون أي تحديث يدوي من المستخدم
  Future<void> _refreshAfterPointsEdit() async {
    final fresh = await DatabaseHelper.instance.getProperty(widget.property.id!);
    final hasCustom = _isCustomPointsJson(fresh?.pointsOverrides);
    if (!mounted) return;
    setState(() {
      _hasCustomPoints = hasCustom;
      widget.property.pointsOverrides = fresh?.pointsOverrides;
    });
    if (_showPoints) {
      final coeffs =
          await PointsCoefficientsController.loadEffectiveForProperty(widget.property.id!);
      if (!mounted) return;
      setState(() => _pointCoeffs = coeffs);
    }
  }

  @override
  void dispose() {
    _schemaCtrl?.removeListener(_syncTotalsWithSchema);
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final n in _colTotals.values) {
      n.dispose();
    }
    _newRoomCtrl.dispose();
    _newRoomFocus.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rooms = await DatabaseHelper.instance.getRooms(widget.property.id!);
    final trashed = await DatabaseHelper.instance.getTrashedRooms(widget.property.id!);
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    setState(() {
      _rooms = rooms;
      _trashCount = trashed.length;
      _loading = false;
    });
    _syncTotalsWithSchema();
  }

  // ---------------------------------------------------------------------
  // هيكل الجدول الديناميكي (أقسام وأعمدة) - وصول وحساب مساعد
  // ---------------------------------------------------------------------

  List<TableSection> get _visibleSections =>
      _schemaCtrl?.schema.sections.where((s) => s.columns.isNotEmpty).toList() ?? [];

  List<TableColumn> get _allColumns =>
      _visibleSections.expand((s) => s.columns).toList(growable: false);

  TableColumn? _findColumn(String columnId) {
    for (final s in _visibleSections) {
      for (final c in s.columns) {
        if (c.id == columnId) return c;
      }
    }
    return null;
  }

  /// يبني/يحدّث إشعارات الإجمالي بحيث تطابق دائمًا الأعمدة الحالية فقط:
  /// يضيف إشعارًا لكل عمود رقمي/منطقي جديد، ويتخلّص من إشعارات الأعمدة
  /// المحذوفة. لا يمسّ بيانات الغرف نفسها إطلاقًا.
  void _syncTotalsWithSchema() {
    final cols = _allColumns;
    final validIds = cols.map((c) => c.id).toSet();
    _colTotals.removeWhere((id, notifier) {
      if (!validIds.contains(id)) {
        notifier.dispose();
        return true;
      }
      return false;
    });
    for (final col in cols) {
      if (col.type == 'text') continue;
      _colTotals.putIfAbsent(col.id, () => ValueNotifier<int>(_columnTotal(col)));
    }
    if (mounted) setState(() {});
  }

  void _recomputeTotal(String columnId) {
    final col = _findColumn(columnId);
    final notifier = _colTotals[columnId];
    if (col == null || notifier == null) return;
    notifier.value = _columnTotal(col);
  }

  void _recomputeAllTotals() {
    for (final entry in _colTotals.entries) {
      final col = _findColumn(entry.key);
      if (col != null) entry.value.value = _columnTotal(col);
    }
  }

  dynamic _getValue(RoomInventory room, TableColumn col) {
    if (col.legacyIndex != null) return room.getValue(col.legacyIndex!);
    return room.getCustomValue(col.id);
  }

  void _setIntValue(RoomInventory room, TableColumn col, int v) {
    if (col.legacyIndex != null) {
      room.setIntValue(col.legacyIndex!, v);
    } else {
      room.setCustomValue(col.id, v);
    }
  }

  void _setTextValue(RoomInventory room, TableColumn col, String v) {
    if (col.legacyIndex != null) {
      room.setTextValue(col.legacyIndex!, v);
    } else {
      room.setCustomValue(col.id, v);
    }
  }

  int _columnTotal(TableColumn col) {
    var sum = 0;
    for (final r in _rooms) {
      if (col.type == 'int') {
        final ctrl = _controllers['${r.id}_${col.id}'];
        final text = ctrl?.text ?? (_getValue(r, col)?.toString() ?? '');
        sum += int.tryParse(text) ?? 0;
      }
    }
    return sum;
  }

  // ---------------------------------------------------------------------
  // نظام النقاط
  // ---------------------------------------------------------------------

  Future<void> _togglePoints() async {
    if (_showPoints) {
      setState(() => _showPoints = false);
      return;
    }
    setState(() => _loadingPoints = true);
    final coeffs =
        await PointsCoefficientsController.loadEffectiveForProperty(widget.property.id!);
    if (!mounted) return;
    setState(() {
      _pointCoeffs = coeffs;
      _showPoints = true;
      _loadingPoints = false;
    });
  }

  bool get _hasAnyPointCoefficient => _pointCoeffs.values.any((v) => v != 0);

  /// مشاركة "كشف النقاط" الداخلي - فعل صريح ومنفصل تمامًا عن زر "حسب النقاط"
  /// في الشاشة، يعيد تحميل المعاملات من جديد دائمًا بغض النظر عن حالة العرض
  Future<void> _sharePoints({required bool asExcel}) async {
    await _runBusy(() async {
      final coeffs =
          await PointsCoefficientsController.loadEffectiveForProperty(widget.property.id!);
      final breakdown = PointsService.compute(rooms: _rooms, coefficients: coeffs);
      if (asExcel) {
        await SharePrintService.sharePointsExcel(
            property: widget.property, rooms: _rooms, points: breakdown);
      } else {
        await SharePrintService.sharePointsPdf(
            property: widget.property, rooms: _rooms, points: breakdown);
      }
    });
  }

  // ---------------------------------------------------------------------
  // تكبير / تصغير احترافي
  // ---------------------------------------------------------------------

  void _zoomBy(double factor) {
    final matrix = _transformCtrl.value.clone();
    final currentScale = matrix.getMaxScaleOnAxis();
    final target = (currentScale * factor).clamp(0.25, 3.0);
    final change = target / currentScale;
    _transformCtrl.value = matrix..scale(change);
  }

  void _resetZoom() {
    _transformCtrl.value = Matrix4.identity();
  }

  // ---------------------------------------------------------------------
  // إدارة الغرف
  // ---------------------------------------------------------------------

  Future<void> _saveRoom(RoomInventory room) async {
    if (room.id == null) return;
    await DatabaseHelper.instance.updateRoom(room);
  }

  Future<void> _addRoomInline() async {
    final name = _newRoomCtrl.text.trim();
    if (name.isEmpty) return;
    final nextOrder = await DatabaseHelper.instance.nextRowOrder(widget.property.id!);
    final room = RoomInventory(
      propertyId: widget.property.id!,
      rowOrder: nextOrder,
      roomName: name,
    );
    final newId = await DatabaseHelper.instance.insertRoom(room);
    room.id = newId;
    _newRoomCtrl.clear();
    // إضافة محلية فورية بدل إعادة تحميل كامل الجدول - أسرع وأنعم بكثير
    setState(() => _rooms.add(room));
    HapticFeedback.lightImpact();
    _newRoomFocus.requestFocus();
  }

  Future<void> _deleteRoom(RoomInventory room) async {
    if (room.id == null) return;

    if (!_trashEnabled) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('حذف الغرفة'),
          content: Text('سلة المهملات معطّلة حاليًا، سيتم حذف "${room.roomName}" نهائيًا. متابعة؟'),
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
      if (confirm != true) return;
      await DatabaseHelper.instance.deleteRoom(room.id!);
    } else {
      await DatabaseHelper.instance.softDeleteRoom(room.id!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('نُقلت "${room.roomName}" إلى سلة المهملات'),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              await DatabaseHelper.instance.restoreRoom(room.id!);
              _load();
            },
          ),
        ));
      }
    }
    // حذف محلي فوري بدل استعلام كامل جديد من قاعدة البيانات
    setState(() {
      _rooms.removeWhere((r) => r.id == room.id);
      _trashCount = _trashEnabled ? _trashCount + 1 : _trashCount;
    });
    _recomputeAllTotals();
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

  double _colWidth(TableColumn col) => col.type == 'text' ? _textColWidth : _numColWidth;

  TextEditingController _ctrlFor(RoomInventory room, TableColumn col) {
    final key = '${room.id}_${col.id}';
    return _controllers.putIfAbsent(key, () {
      final v = _getValue(room, col);
      final text = (v is int && v == 0) || v == null ? '' : v.toString();
      return TextEditingController(text: text);
    });
  }

  // ---------------------------------------------------------------------
  // قائمة الخيارات والمميزات (الزر السفلي)
  // ---------------------------------------------------------------------

  Future<void> _openOptionsSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          // يمنع خطأ Bottom Overflow في كل النوافذ المنبثقة (خصوصًا عند
          // الدوران للوضع الأفقي أو ظهور لوحة المفاتيح) بجعل المحتوى قابلًا
          // للتمرير بدل أن يُجبَر على الارتفاع الكامل للشاشة
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text('خيارات ومميزات',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: const Icon(Icons.dashboard_customize_outlined),
                    title: const Text('هيكل الجدول (الأقسام والأعمدة)'),
                    subtitle: const Text('إضافة/تعديل/حذف أقسام وأعمدة الجدول'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _scaffoldKey.currentState?.openEndDrawer();
                    },
                  ),
                  ListTile(
                    leading: Badge(
                      isLabelVisible: _hasCustomPoints,
                      smallSize: 9,
                      backgroundColor: AppColors.pointsAccent,
                      child: const Icon(Icons.calculate_outlined),
                    ),
                    title: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('تخصيص نقاط هذه العمارة'),
                        if (_hasCustomPoints) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.pointsAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('مخصّصة',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.pointsAccent)),
                          ),
                        ],
                      ],
                    ),
                    subtitle: const Text('معاملات نقاط خاصة بهذه العمارة فقط (فوق الإعداد العام)'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await Navigator.push(
                        context,
                        smoothRoute(PointsDistributionScreen(property: widget.property)),
                      );
                      // تحديث تلقائي لحظي فور الخروج من شاشة تخصيص النقاط،
                      // دون أي حاجة لتحديث يدوي من المستخدم
                      await _refreshAfterPointsEdit();
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.delete_sweep_outlined),
                    title: const Text('تفعيل سلة المهملات'),
                    subtitle: const Text('عند التعطيل، الحذف يكون نهائيًا مباشرة'),
                    value: _trashEnabled,
                    onChanged: (v) async {
                      setSheetState(() => _trashEnabled = v);
                      setState(() => _trashEnabled = v);
                      await DatabaseHelper.instance
                          .setSetting(_kTrashSettingKey, v.toString());
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('سلة المهملات'),
                    subtitle: Text('$_trashCount عنصر محذوف'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await Navigator.push(
                        context,
                        smoothRoute(TrashScreen(property: widget.property)),
                      );
                      _load();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('حول التطبيق'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showAboutDialog(
                        context: context,
                        applicationName: 'كشف حصر الكميات الكهربائية',
                        applicationVersion: '1.0.0',
                      );
                    },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  // ---------------------------------------------------------------------
  // البناء
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      endDrawer: _schemaCtrl == null
          ? null
          : TableStructureDrawer(controller: _schemaCtrl!),
      appBar: AppBar(
        title: Text(widget.property.name),
        actions: [
          IconButton(
            tooltip: 'هيكل الجدول (أقسام وأعمدة)',
            icon: const Icon(Icons.dashboard_customize_outlined),
            onPressed: _schemaCtrl == null
                ? null
                : () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
          IconButton(
            tooltip: _showPoints ? 'إخفاء النقاط' : 'حسب النقاط (عرض فقط)',
            icon: _loadingPoints
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _showPoints ? Icons.calculate : Icons.calculate_outlined,
                    color: _showPoints ? AppColors.pointsAccent : null,
                  ),
            onPressed: _rooms.isEmpty || _loadingPoints ? null : _togglePoints,
          ),
          IconButton(
            tooltip: 'معاينة الطباعة',
            icon: const Icon(Icons.print_outlined),
            onPressed: _rooms.isEmpty || _busy
                ? null
                : () => Navigator.push(
                      context,
                      smoothRoute(
                          PdfPreviewScreen(property: widget.property, rooms: _rooms)),
                    ),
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
              } else if (value == 'points_pdf') {
                _sharePoints(asExcel: false);
              } else if (value == 'points_excel') {
                _sharePoints(asExcel: true);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'pdf', child: Text('مشاركة PDF')),
              const PopupMenuItem(
                  value: 'excel', child: Text('مشاركة Excel (مطابق للأصل)')),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'points_pdf',
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 17, color: AppColors.pointsAccent),
                    const SizedBox(width: 8),
                    const Text('مشاركة كشف النقاط PDF (داخلي)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'points_excel',
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 17, color: AppColors.pointsAccent),
                    const SizedBox(width: 8),
                    const Text('مشاركة كشف النقاط Excel (داخلي)'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _loading || _schemaCtrl == null
          ? const Center(child: CircularProgressIndicator())
          : AnimatedBuilder(
              // يستمع فقط لتغييرات هيكل الجدول (الأقسام/الأعمدة)، فيعيد بناء
              // الرؤوس وعدد الأعمدة حصرًا دون لمس بيانات الغرف أو الاتصال
              // بقاعدة البيانات من جديد
              animation: _schemaCtrl!,
              builder: (context, _) {
                final sections = _visibleSections;
                final cols = _allColumns;
                return Stack(
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: InteractiveViewer(
                            transformationController: _transformCtrl,
                            constrained: false,
                            minScale: 0.25,
                            maxScale: 3.0,
                            boundaryMargin: const EdgeInsets.all(120),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildGroupHeaderRow(sections),
                                  _buildSubHeaderRow(cols),
                                  for (var i = 0; i < _rooms.length; i++)
                                    _dataRow(_rooms[i], cols, i),
                                  _addRoomRow(cols),
                                  _totalsRow(cols),
                                  if (_showPoints) _pointsRow(cols),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_showPoints) _pointsSummaryBanner(cols),
                        _zoomToolbar(),
                      ],
                    ),
                    if (_busy)
                      Container(
                        color: Colors.black.withValues(alpha: 0.15),
                        child: const Center(child: CircularProgressIndicator()),
                      ),
                  ],
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openOptionsSheet,
        icon: Badge(
          isLabelVisible: _hasCustomPoints,
          smallSize: 8,
          backgroundColor: AppColors.pointsAccent,
          child: const Icon(Icons.tune),
        ),
        label: const Text('خيارات ومميزات'),
      ),
    );
  }

  Widget _zoomToolbar() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      color: scheme.surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'تصغير',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove, size: 20),
                  onPressed: () => _zoomBy(0.85),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _resetZoom,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    // AnimatedBuilder يستمع للتحويل مباشرة (حتى أثناء إيماءة القرص)
                    // بدون إعادة بناء بقية الشاشة - رقم النسبة فقط هو اللي بيتحدث
                    child: AnimatedBuilder(
                      animation: _transformCtrl,
                      builder: (context, _) {
                        final percent = (_transformCtrl.value.getMaxScaleOnAxis() * 100).round();
                        return Text('$percent%',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, color: scheme.primary, fontSize: 13));
                      },
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'تكبير',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add, size: 20),
                  onPressed: () => _zoomBy(1.15),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.pinch_outlined, size: 15, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text('أو استخدم إيماءة القرص',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildGroupHeaderRow(List<TableSection> sections) {
    final cells = <Widget>[
      _headerCell('الغرفة', _roomColWidth, isGroup: true),
    ];
    for (final section in sections) {
      final width = section.columns.fold<double>(0.0, (a, c) => a + _colWidth(c));
      cells.add(_headerCell(section.label, width, isGroup: true));
    }
    return Row(children: cells);
  }

  Widget _buildSubHeaderRow(List<TableColumn> cols) {
    // منع تكرار مسميات الأعمدة غير الضروري: أي قسم بعمود واحد فقط بنفس اسم
    // القسم لا داعي لتكرار نفس النص في صف العناوين الفرعية مرة أخرى - بدل
    // ذلك تُلوَّن الخلية بنفس لون رأس القسم فتبدو خلية واحدة ممتدة بصريًا
    final redundant = <String>{};
    for (final section in _visibleSections) {
      if (section.columns.length == 1 &&
          section.columns.first.label.trim() == section.label.trim()) {
        redundant.add(section.columns.first.id);
      }
    }
    return Row(
      children: [
        _headerCell('م / الاسم', _roomColWidth),
        for (final c in cols)
          _headerCell(redundant.contains(c.id) ? '' : c.label, _colWidth(c),
              merged: redundant.contains(c.id)),
      ],
    );
  }

  Widget _headerCell(String text, double width, {bool isGroup = false, bool merged = false}) {
    final scheme = Theme.of(context).colorScheme;
    final solid = isGroup || merged;
    return Container(
      width: width,
      height: _rowHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: solid ? scheme.primary : scheme.primaryContainer,
        border: Border.all(color: Colors.white, width: 0.6),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: solid ? Colors.white : null,
        ),
      ),
    );
  }

  Widget _dataRow(RoomInventory room, List<TableColumn> cols, int index) {
    // تلوين متبادل خفيف جدًا بين الصفوف (Zebra Striping) لسهولة تتبّع الصف
    // أفقيًا دون كسر نظام الألوان المعتمد
    final isAlt = index.isOdd;
    return RepaintBoundary(
      key: ValueKey('row_${room.id}'),
      child: Row(
        children: [
          _roomNameCell(room, isAlt),
          for (final col in cols) _dataCell(room, col, isAlt),
        ],
      ),
    );
  }

  Widget _roomNameCell(RoomInventory room, bool isAlt) {
    final isEditing = _editingRoomId == room.id;
    return Container(
      width: _roomColWidth,
      height: _rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: isAlt ? AppColors.zebraStripe : AppColors.surface,
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: isEditing
                ? TextField(
                    key: ValueKey('room_name_edit_${room.id}'),
                    controller: TextEditingController(text: room.roomName)
                      ..selection = TextSelection.collapsed(offset: room.roomName.length),
                    autofocus: true,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onSubmitted: (v) async {
                      room.roomName = v.trim().isEmpty ? room.roomName : v.trim();
                      setState(() => _editingRoomId = null);
                      await _saveRoom(room);
                    },
                    onTapOutside: (_) async {
                      setState(() => _editingRoomId = null);
                    },
                  )
                : InkWell(
                    onTap: () => setState(() => _editingRoomId = room.id),
                    child: Text(
                      room.roomName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
          ),
          InkWell(
            onTap: () => _deleteRoom(room),
            child: const Icon(Icons.delete_outline, size: 17, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  /// صف إضافة غرفة جديدة داخل الجدول نفسه - بنفس فكرة "أضف صف" في إكسل/جوجل شيتس
  Widget _addRoomRow(List<TableColumn> cols) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: _roomColWidth,
          height: _rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.06),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.4), width: 0.8),
          ),
          child: Row(
            children: [
              Icon(Icons.add_circle_outline, size: 18, color: scheme.primary),
              const SizedBox(width: 4),
              Expanded(
                child: TextField(
                  key: const ValueKey('new_room_name_field'),
                  controller: _newRoomCtrl,
                  focusNode: _newRoomFocus,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'أضف غرفة جديدة...',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addRoomInline(),
                ),
              ),
            ],
          ),
        ),
        for (final col in cols)
          Container(
            width: _colWidth(col),
            height: _rowHeight,
            decoration: BoxDecoration(
              color: AppColors.zebraStripe,
              border: Border.all(color: AppColors.border, width: 0.5),
            ),
          ),
      ],
    );
  }

  Widget _dataCell(RoomInventory room, TableColumn col, bool isAlt) {
    final width = _colWidth(col);
    final baseColor = isAlt ? AppColors.zebraStripe : AppColors.surface;

    final ctrl = _ctrlFor(room, col);
    return Container(
      width: width,
      height: _rowHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: baseColor,
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: TextField(
        // مفتاح فريد لكل خلية (غرفة × عمود) - يمنع أي تصادم في PageStorage
        // بين مئات حقول الجدول المعروضة معًا في نفس الوقت
        key: ValueKey('cell_${room.id}_${col.id}'),
        controller: ctrl,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13),
        keyboardType: col.type == 'int' ? TextInputType.number : TextInputType.text,
        inputFormatters: col.type == 'int' ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 4),
        ),
        // مهم للسلاسة: لا نستدعي setState هنا إطلاقًا. الحقل يعرض نفسه بنفسه
        // عبر الـ controller، ونكتفي بتحديث إشعار العمود الخاص بالإجمالي فقط
        // (خلية واحدة تعاد بناؤها بدل كل الجدول).
        onChanged: (v) {
          if (col.type == 'int') {
            _setIntValue(room, col, int.tryParse(v) ?? 0);
          } else {
            _setTextValue(room, col, v);
          }
          if (col.type == 'int') _recomputeTotal(col.id);
        },
        onEditingComplete: () {
          FocusScope.of(context).unfocus();
          _saveRoom(room);
        },
        onTapOutside: (_) {
          FocusScope.of(context).unfocus();
          _saveRoom(room);
        },
      ),
    );
  }

  Widget _pointsRow(List<TableColumn> cols) {
    return Row(
      children: [
        Container(
          width: _roomColWidth,
          height: _rowHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.pointsAccent.withValues(alpha: 0.09),
            border: Border.all(color: AppColors.pointsAccent.withValues(alpha: 0.25), width: 0.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calculate_outlined, size: 14, color: AppColors.pointsAccent),
              const SizedBox(width: 4),
              const Text('مجموع النقاط',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 11.5, color: AppColors.pointsAccent)),
            ],
          ),
        ),
        for (final col in cols) _pointsCell(col),
      ],
    );
  }

  Widget _pointsCell(TableColumn col) {
    final width = _colWidth(col);
    final coeff = _pointCoeffs[col.id] ?? 0;
    final notifier = _colTotals[col.id];
    if (col.type == 'text' || notifier == null || coeff == 0) {
      return Container(
        width: width,
        height: _rowHeight,
        decoration: BoxDecoration(
          color: AppColors.pointsAccent.withValues(alpha: 0.04),
          border: Border.all(color: AppColors.pointsAccent.withValues(alpha: 0.25), width: 0.5),
        ),
      );
    }
    return Container(
      width: width,
      height: _rowHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.pointsAccent.withValues(alpha: 0.09),
        border: Border.all(color: AppColors.pointsAccent.withValues(alpha: 0.25), width: 0.5),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: notifier,
        builder: (context, total, _) {
          final pts = total * coeff;
          return Text(
            pts == 0 ? '' : _formatPoints(pts),
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.pointsAccent),
          );
        },
      ),
    );
  }

  /// شريط ملخص إجمالي نقاط العمارة - يبقى محدَّثًا لحظيًا مع أي تعديل في
  /// الكميات عبر نفس إشعارات "المجموع" الموجودة أصلًا (بدون إشعارات إضافية)
  Widget _pointsSummaryBanner(List<TableColumn> cols) {
    final notifiers = [for (final c in cols) if (_colTotals[c.id] != null) _colTotals[c.id]!];
    return AnimatedBuilder(
      animation: Listenable.merge(notifiers),
      builder: (context, _) {
        var grand = 0.0;
        for (final c in cols) {
          final coeff = _pointCoeffs[c.id] ?? 0;
          if (coeff == 0 || c.type == 'text') continue;
          grand += (_colTotals[c.id]?.value ?? 0) * coeff;
        }
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.pointsAccent.withValues(alpha: 0.09),
            border: Border(top: BorderSide(color: AppColors.pointsAccent.withValues(alpha: 0.25))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calculate, size: 18, color: AppColors.pointsAccent),
              const SizedBox(width: 8),
              const Text('إجمالي نقاط العمارة:  ',
                  style: TextStyle(fontSize: 13, color: AppColors.pointsAccent)),
              Text('${_formatPoints(grand)} نقطة',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.pointsAccent)),
              const SizedBox(width: 12),
              if (!_hasAnyPointCoefficient)
                Flexible(
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      smoothRoute(PointsDistributionScreen(property: widget.property)),
                    ),
                    child: Text(
                      '(لم تُحدَّد معاملات بعد - اضغط لتحديدها)',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.pointsAccent.withValues(alpha: 0.75),
                          decoration: TextDecoration.underline),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _formatPoints(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Widget _totalsRow(List<TableColumn> cols) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: _roomColWidth,
          height: _rowHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            border: Border.all(color: AppColors.border, width: 0.5),
          ),
          child: const Text('المجموع', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        for (final col in cols)
          Container(
            width: _colWidth(col),
            height: _rowHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              border: Border.all(color: AppColors.border, width: 0.5),
            ),
            child: col.type == 'text' || _colTotals[col.id] == null
                ? const SizedBox.shrink()
                : ValueListenableBuilder<int>(
                    valueListenable: _colTotals[col.id]!,
                    builder: (context, total, _) => Text(
                      total.toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
          ),
      ],
    );
  }
}
